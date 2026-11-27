
public with sharing class LeaveAccrualBatch
    implements Database.Batchable<SObject>, Database.Stateful {

    private Integer accrualYear;
    private Integer accrualMonth;

    private Integer processedCount = 0;
    private Integer skippedCount = 0;

    public LeaveAccrualBatch(Integer yearValue, Integer monthValue) {
        if (yearValue == null || monthValue == null ||
            monthValue < 1 || monthValue > 12) {
            throw new AccrualException('Invalid accrual year or month.');
        }

        accrualYear = yearValue;
        accrualMonth = monthValue;
    }

    // STEP 1: Fetch active employees
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Name, Joining_Date__c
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
            Leave_Configuration__mdt.getInstance('Default_Configuration');

        if (config == null ||
            config.Monthly_Earned_Leave__c == null ||
            config.Joining_Slab_1_10__c == null ||
            config.Joining_Slab_11_20__c == null ||
            config.Joining_Slab_21_End__c == null) {

            throw new AccrualException(
                'Leave Configuration or joining slabs are missing.'
            );
        }

        Decimal monthlyDays = config.Monthly_Earned_Leave__c;

        List<Leave_Type__c> earnedTypes = [
            SELECT Id
            FROM Leave_Type__c
            WHERE Leave_Code__c = 'EL'
            AND Active__c = true
            LIMIT 1
        ];

        if (earnedTypes.isEmpty()) {
            throw new AccrualException(
                'Active Earned Leave type (EL) not found.'
            );
        }

        Id earnedLeaveTypeId = earnedTypes[0].Id;

        Map<Id, Employee__c> employees =
            new Map<Id, Employee__c>();

        Set<Id> employeeIds = new Set<Id>();

        for (SObject record : scope) {
            Employee__c employee = (Employee__c) record;

            if (employee.Joining_Date__c == null ||
                employee.Joining_Date__c > Date.today()) {
                skippedCount++;
                continue;
            }

            employees.put(employee.Id, employee);
            employeeIds.add(employee.Id);
        }

        if (employeeIds.isEmpty()) {
            return;
        }

        Date accrualDate = Date.newInstance(
            accrualYear, accrualMonth, 1
        );

        Date accrualMonthEnd = accrualDate.addMonths(1).addDays(-1);

        String monthKey =
            String.valueOf(accrualYear) + '-' +
            (accrualMonth < 10 ? '0' : '') +
            String.valueOf(accrualMonth);

        // STEP 3: Build unique monthly keys
        Set<String> accrualKeys = new Set<String>();

        for (Id employeeId : employeeIds) {
            accrualKeys.add(
                String.valueOf(employeeId) + '-EL-' + monthKey
            );
        }

        // STEP 4: Check existing accrual logs
        Set<String> existingKeys = new Set<String>();

        for (Leave_Accrual_Log__c logRecord : [
            SELECT Accrual_Key__c
            FROM Leave_Accrual_Log__c
            WHERE Accrual_Key__c IN :accrualKeys
        ]) {
            existingKeys.add(logRecord.Accrual_Key__c);
        }

        // STEP 5: Find annual balances
        Map<Id, Leave_Balance__c> balanceByEmployee =
            new Map<Id, Leave_Balance__c>();

        for (Leave_Balance__c balance : [
            SELECT Id, Employee__c, Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c = :earnedLeaveTypeId
            AND Year__c = :accrualYear
        ]) {
            balanceByEmployee.put(balance.Employee__c, balance);
        }

        // STEP 6: Create missing balances
        List<Leave_Balance__c> newBalances =
            new List<Leave_Balance__c>();

        for (Id employeeId : employeeIds) {
            if (!balanceByEmployee.containsKey(employeeId)) {
                newBalances.add(new Leave_Balance__c(
                    Employee__c = employeeId,
                    Leave_Type__c = earnedLeaveTypeId,
                    Year__c = accrualYear,
                    Accrued_Days__c = 0,
                    Used_Days__c = 0,
                    Pending_Days__c = 0
                ));
            }
        }

        if (!newBalances.isEmpty()) {
            insert newBalances;

            for (Leave_Balance__c balance : newBalances) {
                balanceByEmployee.put(balance.Employee__c, balance);
            }
        }

        // STEP 7: Calculate individual accrual amounts
        List<Leave_Accrual_Log__c> logsToInsert =
            new List<Leave_Accrual_Log__c>();

        Map<String, Leave_Balance__c> balanceByKey =
            new Map<String, Leave_Balance__c>();

        Map<String, Decimal> amountByKey =
            new Map<String, Decimal>();

        for (Id employeeId : employeeIds) {

            String key =
                String.valueOf(employeeId) + '-EL-' + monthKey;

            if (existingKeys.contains(key)) {
                skippedCount++;
                continue;
            }

            Employee__c employee = employees.get(employeeId);
            Date joiningDate = employee.Joining_Date__c;

            // Do not accrue for a month before joining
            if (joiningDate > accrualMonthEnd) {
                skippedCount++;
                continue;
            }

            Decimal accrualAmount = monthlyDays;

            // Apply joining slab only during joining month
            if (joiningDate.year() == accrualYear &&
                joiningDate.month() == accrualMonth) {

                Integer joiningDay = joiningDate.day();

                if (joiningDay <= 10) {
                    accrualAmount = config.Joining_Slab_1_10__c;
                } else if (joiningDay <= 20) {
                    accrualAmount = config.Joining_Slab_11_20__c;
                } else {
                    accrualAmount = config.Joining_Slab_21_End__c;
                }
            }

            Leave_Balance__c balance =
                balanceByEmployee.get(employeeId);

            if (balance == null) {
                skippedCount++;
                continue;
            }

            logsToInsert.add(new Leave_Accrual_Log__c(
                Employee__c = employeeId,
                Leave_Balance__c = balance.Id,
                Accrual_Month__c = accrualDate,
                Accrued_Days__c = accrualAmount,
                Accrual_Type__c = 'Monthly',
                Accrual_Key__c = key
            ));

            balanceByKey.put(key, balance);
            amountByKey.put(key, accrualAmount);
        }

        if (logsToInsert.isEmpty()) {
            return;
        }

        // STEP 8: Insert accrual logs
        insert logsToInsert;

        // STEP 9: Update balances using actual log amounts
        Map<Id, Leave_Balance__c> balancesToUpdate =
            new Map<Id, Leave_Balance__c>();

        for (Leave_Accrual_Log__c logRecord : logsToInsert) {

            Leave_Balance__c balance =
                balanceByKey.get(logRecord.Accrual_Key__c);

            Decimal currentAccrued =
                balance.Accrued_Days__c == null
                ? 0
                : balance.Accrued_Days__c;

            Decimal amount =
                amountByKey.get(logRecord.Accrual_Key__c);

            balance.Accrued_Days__c = currentAccrued + amount;

            balancesToUpdate.put(balance.Id, balance);
        }

        Database.update(
            balancesToUpdate.values(),
            true,
            AccessLevel.SYSTEM_MODE
        );

        processedCount += logsToInsert.size();
    }

    // STEP 10: Final summary
    public void finish(Database.BatchableContext bc) {

        System.debug(LoggingLevel.INFO, 'MONTHLY LEAVE ACCRUAL COMPLETED');
        System.debug(LoggingLevel.INFO, 'Year: ' + accrualYear);
        System.debug(LoggingLevel.INFO, 'Month: ' + accrualMonth);
        System.debug(LoggingLevel.INFO, 'Successfully processed: ' + processedCount);
        System.debug(LoggingLevel.INFO, 'Skipped: ' + skippedCount);
    }

    public class AccrualException extends Exception {}
}
