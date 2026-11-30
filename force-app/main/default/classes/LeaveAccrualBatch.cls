
public with sharing class LeaveAccrualBatch
    implements Database.Batchable<SObject>, Database.Stateful {

    private Integer accrualYear;
    private Integer accrualMonth;

    private Integer processedCount = 0;
    private Integer skippedCount = 0;

    public LeaveAccrualBatch(Integer yearValue, Integer monthValue) {
        if (yearValue == null || monthValue == null ||
            monthValue < 1 || monthValue > 12) {
            throw new AccrualException('Invalid year or month.');
        }

        accrualYear = yearValue;
        accrualMonth = monthValue;
    }

    // Get active employees
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Joining_Date__c
            FROM Employee__c
            WHERE Active__c = true
        ]);
    }

    // Process employees
    public void execute(Database.BatchableContext bc, List<SObject> scope) {

        Leave_Configuration__mdt config =
            Leave_Configuration__mdt.getInstance('Default_Configuration');

        if (config == null ||
            config.Monthly_Earned_Leave__c == null ||
            config.Monthly_Casual_Leave__c == null ||
            config.Joining_Slab_1_10__c == null ||
            config.Joining_Slab_11_20__c == null ||
            config.Joining_Slab_21_End__c == null) {
            throw new AccrualException('Leave configuration is missing.');
        }

        // Get EL and CL types
        Map<String, Id> typeIds = new Map<String, Id>();

        for (Leave_Type__c lt : [
            SELECT Id, Leave_Code__c
            FROM Leave_Type__c
            WHERE Leave_Code__c IN ('EL', 'CL')
            AND Active__c = true
        ]) {
            typeIds.put(lt.Leave_Code__c, lt.Id);
        }

        if (!typeIds.containsKey('EL') || !typeIds.containsKey('CL')) {
            throw new AccrualException('Active EL or CL leave type not found.');
        }

        Date monthStart = Date.newInstance(accrualYear, accrualMonth, 1);
        Date monthEnd = monthStart.addMonths(1).addDays(-1);

        String monthKey = accrualYear + '-' +
            (accrualMonth < 10 ? '0' : '') + accrualMonth;

        Map<Id, Employee__c> employees = new Map<Id, Employee__c>();

        for (SObject record : scope) {
            Employee__c emp = (Employee__c)record;

            if (emp.Joining_Date__c != null &&
                emp.Joining_Date__c <= Date.today()) {
                employees.put(emp.Id, emp);
            } else {
                skippedCount++;
            }
        }

        if (employees.isEmpty()) return;

        Set<Id> employeeIds = employees.keySet();

        // Create unique keys for EL and CL
        Set<String> keys = new Set<String>();

        for (Id empId : employeeIds) {
            keys.add(empId + '-EL-' + monthKey);
            keys.add(empId + '-CL-' + monthKey);
        }

        Set<String> existingKeys = new Set<String>();

        for (Leave_Accrual_Log__c log : [
            SELECT Accrual_Key__c
            FROM Leave_Accrual_Log__c
            WHERE Accrual_Key__c IN :keys
        ]) {
            existingKeys.add(log.Accrual_Key__c);
        }

        // Find existing yearly balances
        Map<String, Leave_Balance__c> balances = new Map<String, Leave_Balance__c>();
        Set<String> duplicateBalances = new Set<String>();

        for (Leave_Balance__c bal : [
            SELECT Id, Employee__c, Leave_Type__c,
                   Leave_Type__r.Leave_Code__c, Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c IN :typeIds.values()
            AND Year__c = :accrualYear
        ]) {
            String key = bal.Employee__c + '-' + bal.Leave_Type__r.Leave_Code__c;

            if (balances.containsKey(key)) {
                duplicateBalances.add(key);
            } else {
                balances.put(key, bal);
            }
        }

        // Create missing balances
        List<Leave_Balance__c> newBalances = new List<Leave_Balance__c>();

        for (Id empId : employeeIds) {
            for (String code : new List<String>{'EL', 'CL'}) {
                String key = empId + '-' + code;

                if (!balances.containsKey(key) && !duplicateBalances.contains(key)) {
                    newBalances.add(new Leave_Balance__c(
                        Employee__c = empId,
                        Leave_Type__c = typeIds.get(code),
                        Year__c = accrualYear,
                        Balance_Key__c = empId + '-' + typeIds.get(code) + '-' + accrualYear,
                        Accrued_Days__c = 0,
                        Used_Days__c = 0,
                        Pending_Days__c = 0
                    ));
                }
            }
        }

        if (!newBalances.isEmpty()) {
            insert newBalances;

            for (Leave_Balance__c bal : newBalances) {
                String code = bal.Leave_Type__c == typeIds.get('EL') ? 'EL' : 'CL';
                balances.put(bal.Employee__c + '-' + code, bal);
            }
        }

        // Create monthly accrual logs
        List<Leave_Accrual_Log__c> logs = new List<Leave_Accrual_Log__c>();
        Map<Id, Decimal> amounts = new Map<Id, Decimal>();

        for (Id empId : employeeIds) {
            Employee__c emp = employees.get(empId);
            Date joiningDate = emp.Joining_Date__c;

            if (joiningDate > monthEnd) continue;

            for (String code : new List<String>{'EL', 'CL'}) {

                String logKey = empId + '-' + code + '-' + monthKey;
                String balanceKey = empId + '-' + code;

                if (existingKeys.contains(logKey) ||
                    duplicateBalances.contains(balanceKey)) {
                    skippedCount++;
                    continue;
                }

                Leave_Balance__c bal = balances.get(balanceKey);
                if (bal == null) continue;

                Decimal amount;

                if (code == 'CL') {
                    amount = config.Monthly_Casual_Leave__c;
                } else {
                    amount = config.Monthly_Earned_Leave__c;

                    // EL joining-month slabs only
                    if (joiningDate.year() == accrualYear &&
                        joiningDate.month() == accrualMonth) {

                        Integer day = joiningDate.day();

                        if (day <= 10) {
                            amount = config.Joining_Slab_1_10__c;
                        } else if (day <= 20) {
                            amount = config.Joining_Slab_11_20__c;
                        } else {
                            amount = config.Joining_Slab_21_End__c;
                        }
                    }
                }

                logs.add(new Leave_Accrual_Log__c(
                    Employee__c = empId,
                    Leave_Balance__c = bal.Id,
                    Accrual_Month__c = monthStart,
                    Accrued_Days__c = amount,
                    Accrual_Type__c = 'Monthly',
                    Accrual_Key__c = logKey
                ));

                amounts.put(bal.Id, amount);
            }
        }

        if (logs.isEmpty()) return;

        insert logs;

        // Update balances
        Map<Id, Leave_Balance__c> updates = new Map<Id, Leave_Balance__c>();

        for (Leave_Accrual_Log__c log : logs) {
            Leave_Balance__c bal = balances.get(
                log.Employee__c + '-' +
                (log.Accrual_Key__c.contains('-EL-') ? 'EL' : 'CL')
            );

            if (!updates.containsKey(bal.Id)) {
                updates.put(bal.Id, new Leave_Balance__c(
                    Id = bal.Id,
                    Accrued_Days__c = bal.Accrued_Days__c == null
                        ? 0 : bal.Accrued_Days__c
                ));
            }

            Leave_Balance__c updateBal = updates.get(bal.Id);
            updateBal.Accrued_Days__c += log.Accrued_Days__c;
        }

        Database.update(updates.values(), true, AccessLevel.SYSTEM_MODE);

        processedCount += logs.size();
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Leave accrual completed.');
        System.debug('Year: ' + accrualYear);
        System.debug('Month: ' + accrualMonth);
        System.debug('Processed: ' + processedCount);
        System.debug('Skipped: ' + skippedCount);
    }

    public class AccrualException extends Exception {}
}
