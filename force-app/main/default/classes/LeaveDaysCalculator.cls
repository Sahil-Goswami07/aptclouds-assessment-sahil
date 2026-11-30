
public with sharing class LeaveDaysCalculator {

    // Bulk method: calculate working days for multiple requests.
    public static void calculateWorkingDays(
        List<Leave_Request__c> requests
    ) {
        if (requests == null || requests.isEmpty()) {
            return;
        }

        Date earliestDate;
        Date latestDate;

        // Find the overall date range.
        for (Leave_Request__c request : requests) {

            if (request.Start_Date__c == null ||
                request.End_Date__c == null) {

                request.addError(
                    'Start Date and End Date are required.'
                );
                continue;
            }

            if (request.End_Date__c < request.Start_Date__c) {

                request.addError(
                    'End Date cannot be earlier than Start Date.'
                );
                continue;
            }

            if (earliestDate == null ||
                request.Start_Date__c < earliestDate) {
                earliestDate = request.Start_Date__c;
            }

            if (latestDate == null ||
                request.End_Date__c > latestDate) {
                latestDate = request.End_Date__c;
            }
        }

        if (earliestDate == null || latestDate == null) {
            return;
        }

        // Fetch all holidays in one SOQL query.
        Set<Date> holidays = new Set<Date>();

        for (Holiday__c holiday : [
            SELECT Holiday_Date__c
            FROM Holiday__c
            WHERE Holiday_Date__c >= :earliestDate
            AND Holiday_Date__c <= :latestDate
        ]) {
            if (holiday.Holiday_Date__c != null) {
                holidays.add(holiday.Holiday_Date__c);
            }
        }

        // Calculate working days for every request.
        for (Leave_Request__c request : requests) {

            if (request.Start_Date__c == null ||
                request.End_Date__c == null ||
                request.End_Date__c < request.Start_Date__c) {
                continue;
            }

            Decimal workingDays = 0;

            for (
                Date currentDate = request.Start_Date__c;
                currentDate <= request.End_Date__c;
                currentDate = currentDate.addDays(1)
            ) {

                String dayNumber = Datetime.newInstance(
                    currentDate,
                    Time.newInstance(12, 0, 0, 0)
                ).format('u');

                // Saturday = 6, Sunday = 7.
                if (dayNumber == '6' || dayNumber == '7') {
                    continue;
                }

                if (holidays.contains(currentDate)) {
                    continue;
                }

                workingDays++;
            }

            // Half day applies only to a single working day.
            if (request.Is_Half_Day__c == true &&
                workingDays == 1) {
                request.Working_Days__c = 0.5;
            } else {
                request.Working_Days__c = workingDays;
            }
        }
    }

    // Keep the original single-record method for existing callers.
    public static Decimal calculateWorkingDays(
        Date startDate,
        Date endDate,
        Boolean isHalfDay
    ) {
        if (startDate == null || endDate == null) {
            throw new IllegalArgumentException(
                'Start Date and End Date are required.'
            );
        }

        if (endDate < startDate) {
            throw new IllegalArgumentException(
                'End Date cannot be earlier than Start Date.'
            );
        }

        Leave_Request__c request = new Leave_Request__c(
            Start_Date__c = startDate,
            End_Date__c = endDate,
            Is_Half_Day__c = isHalfDay
        );

        calculateWorkingDays(
            new List<Leave_Request__c>{ request }
        );

        return request.Working_Days__c;
    }
}
