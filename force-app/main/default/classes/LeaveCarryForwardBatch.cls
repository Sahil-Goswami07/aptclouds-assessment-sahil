
public with sharing class LeaveCarryForwardBatch
    implements Database.Batchable<SObject>, Database.Stateful {

    private Integer sourceYear;
    private Integer processedCount = 0;
    private Integer skippedCount = 0;

    public LeaveCarryForwardBatch(Integer yearValue) {
        if (yearValue == null || yearValue < 2000) {
            throw new CarryForwardException(
                'Invalid source year.'
            );
        }

        sourceYear = yearValue;
    }

    // STEP 1: Fetch active employees
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Name
            FROM Employee__c
            WHERE Active__c = true
        ]);
    }

    // STEP 2: Process employees
    public void execute(
        Database.BatchableContext bc,
        List<SObject> scope
    ) {
        Leave_Configuration__mdt config =
            Leave_Configuration__mdt.getInstance(
                'Default_Configuration'
            );

        if (config == null ||
            config.Carry_Forward_Cap__c == null) {

            throw new CarryForwardException(
                'Carry-forward configuration is missing.'
            );
        }

        Decimal carryForwardCap =
            config.Carry_Forward_Cap__c;

        if (carryForwardCap < 0) {
            throw new CarryForwardException(
                'Carry-forward cap cannot be negative.'
            );
        }

        // STEP 3: Find Earned Leave type
        List<Leave_Type__c> earnedTypes = [
            SELECT Id
            FROM Leave_Type__c
            WHERE Leave_Code__c = 'EL'
            AND Active__c = true
            LIMIT 1
        ];

        if (earnedTypes.isEmpty()) {
            throw new CarryForwardException(
                'Active Earned Leave type (EL) not found.'
            );
        }

        Id earnedTypeId = earnedTypes[0].Id;
        Integer targetYear = sourceYear + 1;

        Set<Id> employeeIds = new Set<Id>();

        for (SObject record : scope) {
            employeeIds.add(record.Id);
        }

        if (employeeIds.isEmpty()) {
            return;
        }

        // STEP 4: Fetch source year balances
        Map<Id, Leave_Balance__c> sourceBalances =
            new Map<Id, Leave_Balance__c>();

        for (Leave_Balance__c balance : [
            SELECT Id, Employee__c, Accrued_Days__c,
                   Used_Days__c, Pending_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c = :earnedTypeId
            AND Year__c = :sourceYear
        ]) {
            if (sourceBalances.containsKey(balance.Employee__c)) {
                throw new CarryForwardException(
                    'Duplicate source year balances found for employee: ' +
                    balance.Employee__c
                );
            }

            sourceBalances.put(balance.Employee__c, balance);
        }

        // STEP 5: Build unique carry-forward keys
        Set<String> carryKeys = new Set<String>();

        for (Id employeeId : employeeIds) {
            carryKeys.add(
                String.valueOf(employeeId) +
                '-EL-CF-' + String.valueOf(targetYear)
            );
        }

        // STEP 6: Check existing carry-forward logs
        Set<String> existingKeys = new Set<String>();

        for (Leave_Accrual_Log__c logRecord : [
            SELECT Accrual_Key__c
            FROM Leave_Accrual_Log__c
            WHERE Accrual_Key__c IN :carryKeys
        ]) {
            existingKeys.add(logRecord.Accrual_Key__c);
        }

        // STEP 7: Fetch existing target year balances
        Map<Id, Leave_Balance__c> targetBalances =
            new Map<Id, Leave_Balance__c>();

        for (Leave_Balance__c balance : [
            SELECT Id, Employee__c, Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c = :earnedTypeId
            AND Year__c = :targetYear
        ]) {
            if (targetBalances.containsKey(balance.Employee__c)) {
                throw new CarryForwardException(
                    'Duplicate target year balances found for employee: ' +
                    balance.Employee__c
                );
            }

            targetBalances.put(balance.Employee__c, balance);
        }

        // STEP 8: Calculate carry-forward amounts
        Map<Id, Decimal> amountByEmployee =
            new Map<Id, Decimal>();

        List<Leave_Balance__c> newBalances =
            new List<Leave_Balance__c>();

        for (Id employeeId : employeeIds) {

            String key =
                String.valueOf(employeeId) +
                '-EL-CF-' + String.valueOf(targetYear);

            // Prevent duplicate carry forward
            if (existingKeys.contains(key)) {
                skippedCount++;
                continue;
            }

            Leave_Balance__c source =
                sourceBalances.get(employeeId);

            if (source == null) {
                skippedCount++;
                continue;
            }

            Decimal accrued = source.Accrued_Days__c == null
                ? 0 : source.Accrued_Days__c;

            Decimal used = source.Used_Days__c == null
                ? 0 : source.Used_Days__c;

            Decimal pending = source.Pending_Days__c == null
                ? 0 : source.Pending_Days__c;

            Decimal available = accrued - used - pending;

            if (available <= 0) {
                skippedCount++;
                continue;
            }

            Decimal carryAmount =
                available > carryForwardCap
                ? carryForwardCap
                : available;

            amountByEmployee.put(employeeId, carryAmount);

            // Create target balance if missing
            if (!targetBalances.containsKey(employeeId)) {

                newBalances.add(
                    new Leave_Balance__c(
                        Employee__c = employeeId,
                        Leave_Type__c = earnedTypeId,
                        Year__c = targetYear,
                        Accrued_Days__c = 0,
                        Used_Days__c = 0,
                        Pending_Days__c = 0
                    )
                );
            }
        }

        // STEP 9: Insert missing target balances
        if (!newBalances.isEmpty()) {
            insert newBalances;
        }

        // IMPORTANT FIX:
        // Re-query target balances after insertion.
        // This ensures every target balance has a valid database Id.
        targetBalances.clear();

        for (Leave_Balance__c balance : [
            SELECT Id, Employee__c, Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c = :earnedTypeId
            AND Year__c = :targetYear
            FOR UPDATE
        ]) {
            if (targetBalances.containsKey(balance.Employee__c)) {
                throw new CarryForwardException(
                    'Duplicate target balances found after insertion.'
                );
            }

            targetBalances.put(balance.Employee__c, balance);
        }

        // STEP 10: Prepare logs and balance updates
        List<Leave_Accrual_Log__c> logsToInsert =
            new List<Leave_Accrual_Log__c>();

        Map<Id, Leave_Balance__c> balancesToUpdate =
            new Map<Id, Leave_Balance__c>();

        Date carryForwardDate =
            Date.newInstance(targetYear, 1, 1);

        for (Id employeeId : amountByEmployee.keySet()) {

            Decimal carryAmount =
                amountByEmployee.get(employeeId);

            Leave_Balance__c target =
                targetBalances.get(employeeId);

            // Never create a log without a target balance
            if (target == null || target.Id == null) {
                throw new CarryForwardException(
                    'Target leave balance could not be found for employee: ' +
                    employeeId
                );
            }

            String key =
                String.valueOf(employeeId) +
                '-EL-CF-' + String.valueOf(targetYear);

            logsToInsert.add(
                new Leave_Accrual_Log__c(
                    Employee__c = employeeId,
                    Leave_Balance__c = target.Id,
                    Accrual_Month__c = carryForwardDate,
                    Accrued_Days__c = carryAmount,
                    Accrual_Type__c = 'Carry Forward',
                    Accrual_Key__c = key
                )
            );

            Decimal currentAccrued =
                target.Accrued_Days__c == null
                ? 0 : target.Accrued_Days__c;

            target.Accrued_Days__c =
                currentAccrued + carryAmount;

            balancesToUpdate.put(target.Id, target);
        }

        // STEP 11: Insert logs and update balances
        if (!logsToInsert.isEmpty()) {

            insert logsToInsert;

            Database.update(
                balancesToUpdate.values(),
                true,
                AccessLevel.SYSTEM_MODE
            );

            processedCount += logsToInsert.size();
        }
    }

    // STEP 12: Final summary
    public void finish(Database.BatchableContext bc) {

        System.debug(
            LoggingLevel.INFO,
            'CARRY FORWARD COMPLETED'
        );

        System.debug(
            LoggingLevel.INFO,
            'Source Year: ' + sourceYear
        );

        System.debug(
            LoggingLevel.INFO,
            'Target Year: ' + (sourceYear + 1)
        );

        System.debug(
            LoggingLevel.INFO,
            'Successfully Processed: ' + processedCount
        );

        System.debug(
            LoggingLevel.INFO,
            'Skipped: ' + skippedCount
        );
    }

    public class CarryForwardException extends Exception {}
}
