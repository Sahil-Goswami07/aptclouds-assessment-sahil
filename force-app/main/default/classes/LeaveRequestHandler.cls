
public with sharing class LeaveRequestHandler {

    public static void handleBeforeInsert(
        List<Leave_Request__c> newRecords
    ) {

        // 1. Automatically assign yearly leave balances.
        assignYearlyBalances(newRecords);

        // 2. Calculate working days in bulk.
        LeaveDaysCalculator.calculateWorkingDays(newRecords);

        // 3. Validate leave balance.
        LeaveBalanceValidator.validateBalance(
            newRecords,
            null
        );

        // 4. Validate overlapping leave requests.
        LeaveOverlapValidator.validateRequests(newRecords);

        // 5. Validate team availability.
        TeamAvailabilityValidator.validateRequests(newRecords);
    }


    public static void handleBeforeUpdate(
        List<Leave_Request__c> newRecords,
        Map<Id, Leave_Request__c> oldMap
    ) {

        // 1. Assign yearly balances.
        assignYearlyBalances(newRecords);

        // 2. Collect requests whose dates or half-day status changed.
        List<Leave_Request__c> requestsToCalculate =
            new List<Leave_Request__c>();

        for (Leave_Request__c request : newRecords) {

            Leave_Request__c oldRequest =
                oldMap.get(request.Id);

            Boolean datesChanged =
                request.Start_Date__c != oldRequest.Start_Date__c ||
                request.End_Date__c != oldRequest.End_Date__c ||
                request.Is_Half_Day__c != oldRequest.Is_Half_Day__c;

            if (datesChanged) {
                requestsToCalculate.add(request);
            }
        }

        // 3. Calculate working days in bulk.
        if (!requestsToCalculate.isEmpty()) {
            LeaveDaysCalculator.calculateWorkingDays(
                requestsToCalculate
            );
        }

        // 4. Validate leave balance.
        LeaveBalanceValidator.validateBalance(
            newRecords,
            oldMap
        );

        // 5. Validate overlapping requests.
        LeaveOverlapValidator.validateRequests(
            newRecords
        );

        // 6. Validate team availability.
        TeamAvailabilityValidator.validateRequests(
            newRecords
        );
    }


    // Automatically select balance based on employee,
    // leave type and calendar year.
    private static void assignYearlyBalances(
        List<Leave_Request__c> requests
    ) {

        Set<Id> employeeIds = new Set<Id>();
        Set<Id> leaveTypeIds = new Set<Id>();
        Set<Decimal> years = new Set<Decimal>();

        // Collect employee, leave type and year information.
        for (Leave_Request__c request : requests) {

            if (
                request.Employee__c == null ||
                request.Leave_Type__c == null ||
                request.Start_Date__c == null
            ) {

                request.addError(
                    'Employee, Leave Type and Start Date are required.'
                );

                continue;
            }

            // Reject cross-year requests.
            if (
                request.End_Date__c != null &&
                request.Start_Date__c.year() !=
                request.End_Date__c.year()
            ) {

                request.addError(
                    'A leave request cannot cross calendar years. ' +
                    'Please submit separate requests for each year.'
                );

                continue;
            }

            employeeIds.add(request.Employee__c);
            leaveTypeIds.add(request.Leave_Type__c);

            years.add(
                Decimal.valueOf(
                    String.valueOf(request.Start_Date__c.year())
                )
            );
        }

        if (employeeIds.isEmpty()) {
            return;
        }

        // Fetch matching balances in one SOQL query.
        List<Leave_Balance__c> matchingBalances = [
            SELECT Id, Employee__c, Leave_Type__c, Year__c
            FROM Leave_Balance__c
            WHERE Employee__c IN :employeeIds
            AND Leave_Type__c IN :leaveTypeIds
            AND Year__c IN :years
        ];

        // Map balances using employee + leave type + year.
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

        // Assign the correct balance to each request.
        for (Leave_Request__c request : requests) {

            if (
                request.Employee__c == null ||
                request.Leave_Type__c == null ||
                request.Start_Date__c == null ||
                (
                    request.End_Date__c != null &&
                    request.Start_Date__c.year() !=
                    request.End_Date__c.year()
                )
            ) {
                continue;
            }

            Decimal requestYear = Decimal.valueOf(
                String.valueOf(request.Start_Date__c.year())
            );

            String key =
                String.valueOf(request.Employee__c) + '-' +
                String.valueOf(request.Leave_Type__c) + '-' +
                String.valueOf(requestYear);

            List<Leave_Balance__c> balances =
                balanceMap.get(key);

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

                request.Leave_Balance__c =
                    balances[0].Id;
            }
        }
    }
}
