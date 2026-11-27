
public with sharing class LeaveCarryForwardBatch
    implements Database.Batchable<SObject>, Database.Stateful {

    private Integer sourceYear;
    private Integer processedCount = 0;
    private Integer skippedCount = 0;

    public LeaveCarryForwardBatch(Integer yearValue) {
        if (yearValue == null || yearValue < 2000) {
            throw new CarryForwardException('Invalid source year.');
        }
        sourceYear = yearValue;
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Name
            FROM Employee__c
            WHERE Active__c = true
        ]);
    }

    public void execute(
        Database.BatchableContext bc,
        List<SObject> scope
    ) {
        Leave_Configuration__mdt config =
            Leave_Configuration__mdt.getInstance('Default_Configuration');

        if (config == null || config.Carry_Forward_Cap__c == null) {
            throw new CarryForwardException(
                'Carry-forward configuration is missing.'
            );
        }

        Decimal carryForwardCap = config.Carry_Forward_Cap__c;

        if (carryForwardCap < 0) {
            throw new CarryForwardException(
                'Carry-forward cap cannot be negative.'
            );
        }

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
            sourceBalances.put(balance.Employee__c, balance);
        }


        Set<String> carryKeys = new Set<String>();

        for (Id employeeId : employeeIds) {
            carryKeys.add(
                String.valueOf(employeeId) +
                '-EL-CF-' + String.valueOf(targetYear)
            );
        }

   
        Set<String> existingKeys = new Set<String>();

        for (Leave_Accrual_Log__c logRecord : [
            SELECT Accrual_Key__c
            FROM Leave_Accrual_Log__c
            WHERE Accrual_Key__c IN :carryKeys
        ]) {
            existingKeys.add(logRecord.Accrual_Key__c);
        }

      
        Map<Id, Leave_Balance__c> targetBalances =
            new Map<Id, Leave_Balance__c>();

        for (Leave_Balance__c balance : [
            SELECT Id, Employee__c, Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c = :earnedTypeId
            AND Year__c = :targetYear
        ]) {
            targetBalances.put(balance.Employee__c, balance);
        }

        List<Leave_Balance__c> newBalances =
            new List<Leave_Balance__c>();

        
        Map<Id, Decimal> amountByEmployee =
            new Map<Id, Decimal>();

        for (Id employeeId : employeeIds) {
            String key =
                String.valueOf(employeeId) +
                '-EL-CF-' + String.valueOf(targetYear);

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

            if (!targetBalances.containsKey(employeeId)) {
                Leave_Balance__c newBalance =
                    new Leave_Balance__c(
                        Employee__c = employeeId,
                        Leave_Type__c = earnedTypeId,
                        Year__c = targetYear,
                        Accrued_Days__c = 0,
                        Used_Days__c = 0,
                        Pending_Days__c = 0
                    );

                newBalances.add(newBalance);
                targetBalances.put(employeeId, newBalance);
            }
        }

        // Insert missing next-year balances
        if (!newBalances.isEmpty()) {
            insert newBalances;
        }

        // Prepare logs and balance updates
        List<Leave_Accrual_Log__c> logsToInsert =
            new List<Leave_Accrual_Log__c>();

        Map<Id, Leave_Balance__c> balancesToUpdate =
            new Map<Id, Leave_Balance__c>();

        Date carryForwardDate = Date.newInstance(targetYear, 1, 1);

        for (Id employeeId : amountByEmployee.keySet()) {
            Decimal carryAmount = amountByEmployee.get(employeeId);

            Leave_Balance__c target =
                targetBalances.get(employeeId);

            String key =
                String.valueOf(employeeId) +
                '-EL-CF-' + String.valueOf(targetYear);

            logsToInsert.add(new Leave_Accrual_Log__c(
                Employee__c = employeeId,
                Leave_Balance__c = target.Id,
                Accrual_Month__c = carryForwardDate,
                Accrued_Days__c = carryAmount,
                Accrual_Type__c = 'Carry Forward',
                Accrual_Key__c = key
            ));

            Decimal currentAccrued =
                target.Accrued_Days__c == null
                ? 0 : target.Accrued_Days__c;

            target.Accrued_Days__c =
                currentAccrued + carryAmount;

            balancesToUpdate.put(target.Id, target);
        }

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

    public void finish(Database.BatchableContext bc) {
        System.debug(LoggingLevel.INFO,
            'CARRY FORWARD COMPLETED. Source year: ' + sourceYear);

        System.debug(LoggingLevel.INFO,
            'Target year: ' + (sourceYear + 1));

        System.debug(LoggingLevel.INFO,
            'Successfully processed: ' + processedCount);

        System.debug(LoggingLevel.INFO,
            'Skipped: ' + skippedCount);
    }

    public class CarryForwardException extends Exception {}
}
