
public with sharing class LeaveRequestHandler {

    public static void handleBeforeInsert(
        List<Leave_Request__c> newRecords
    ) {
        assignYearlyBalances(newRecords);

        for (Leave_Request__c request : newRecords) {
            calculateDays(request);
        }

        LeaveBalanceValidator.validateBalance(newRecords, null);
        LeaveOverlapValidator.validateRequests(newRecords);
    }

    public static void handleBeforeUpdate(
        List<Leave_Request__c> newRecords,
        Map<Id, Leave_Request__c> oldMap
    ) {
        assignYearlyBalances(newRecords);

        for (Leave_Request__c request : newRecords) {

            Leave_Request__c oldRequest = oldMap.get(request.Id);

            Boolean datesChanged =
                request.Start_Date__c != oldRequest.Start_Date__c ||
                request.End_Date__c != oldRequest.End_Date__c ||
                request.Is_Half_Day__c != oldRequest.Is_Half_Day__c;

            if (datesChanged) {
                calculateDays(request);
            }
        }

        LeaveBalanceValidator.validateBalance(newRecords, oldMap);
        LeaveOverlapValidator.validateRequests(newRecords);
    }

    // Automatically select balance based on employee, leave type and year
    private static void assignYearlyBalances(
        List<Leave_Request__c> requests
    ) {
        Set<Id> employeeIds = new Set<Id>();
        Set<Id> leaveTypeIds = new Set<Id>();
        Set<Decimal> years = new Set<Decimal>();

        for (Leave_Request__c request : requests) {

            if (request.Employee__c == null ||
                request.Leave_Type__c == null ||
                request.Start_Date__c == null) {
                request.addError(
                    'Employee, Leave Type and Start Date are required.'
                );
                continue;
            }

            // Until cross-year splitting is implemented, reject such requests.
            if (request.End_Date__c != null &&
                request.Start_Date__c.year() != request.End_Date__c.year()) {
                request.addError(
                    'A leave request cannot cross calendar years. ' +
                    'Please submit separate requests for each year.'
                );
                continue;
            }

            employeeIds.add(request.Employee__c);
            leaveTypeIds.add(request.Leave_Type__c);
            years.add(Decimal.valueOf(
                String.valueOf(request.Start_Date__c.year())
            ));
        }

        if (employeeIds.isEmpty()) {
            return;
        }

        List<Leave_Balance__c> matchingBalances = [
            SELECT Id, Employee__c, Leave_Type__c, Year__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c IN :leaveTypeIds
            AND Year__c IN :years
        ];

        Map<String, List<Leave_Balance__c>> balanceMap =
            new Map<String, List<Leave_Balance__c>>();

        for (Leave_Balance__c balance : matchingBalances) {

            String key =
                String.valueOf(balance.Employee__c) + '-' +
                String.valueOf(balance.Leave_Type__c) + '-' +
                String.valueOf(balance.Year__c);

            if (!balanceMap.containsKey(key)) {
                balanceMap.put(
                    key,
                    new List<Leave_Balance__c>()
                );
            }

            balanceMap.get(key).add(balance);
        }

        for (Leave_Request__c request : requests) {

            if (request.Employee__c == null ||
                request.Leave_Type__c == null ||
                request.Start_Date__c == null ||
                (request.End_Date__c != null &&
                 request.Start_Date__c.year() != request.End_Date__c.year())) {
                continue;
            }

            Decimal requestYear = Decimal.valueOf(
                String.valueOf(request.Start_Date__c.year())
            );

            String key =
                String.valueOf(request.Employee__c) + '-' +
                String.valueOf(request.Leave_Type__c) + '-' +
                String.valueOf(requestYear);

            List<Leave_Balance__c> balances = balanceMap.get(key);

            if (balances == null || balances.isEmpty()) {
                request.addError(
                    'No leave balance exists for this employee, leave type ' +
                    'and year. Please contact HR.'
                );
            } else if (balances.size() > 1) {
                request.addError(
                    'Multiple leave balances exist for this year and leave type. ' +
                    'Please contact HR to resolve the duplicate balances.'
                );
            } else {
                request.Leave_Balance__c = balances[0].Id;
            }
        }
    }

    private static void calculateDays(
        Leave_Request__c request
    ) {
        try {
            request.Working_Days__c =
                LeaveDaysCalculator.calculateWorkingDays(
                    request.Start_Date__c,
                    request.End_Date__c,
                    request.Is_Half_Day__c
                );
        } catch (Exception e) {
            request.addError(e.getMessage());
        }
    }
}
