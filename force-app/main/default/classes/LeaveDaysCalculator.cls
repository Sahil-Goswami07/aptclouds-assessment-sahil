public with sharing class LeaveDaysCalculator {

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

        Set<Date> holidays = new Set<Date>();

        for (Holiday__c holiday : [
            SELECT Holiday_Date__c
            FROM Holiday__c
            WHERE Holiday_Date__c >= :startDate
            AND Holiday_Date__c <= :endDate
        ]) {
            holidays.add(holiday.Holiday_Date__c);
        }

        Decimal workingDays = 0;

        for (
            Date currentDate = startDate;
            currentDate <= endDate;
            currentDate = currentDate.addDays(1)
        ){
            String dayNumber = DateTime.newInstance(
                currentDate,
                Time.newInstance(12, 0, 0, 0)
            ).format('u');

            if (dayNumber == '6' || dayNumber == '7') {
                continue;
            }
            if (holidays.contains(currentDate)) {
                continue;
            }

             workingDays++;
        }

          if (isHalfDay == true && workingDays == 1) {
            return 0.5;
        }

        return workingDays;
    }
}