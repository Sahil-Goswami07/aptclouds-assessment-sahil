
public with sharing class LeaveAccrualScheduler
    implements Schedulable {

    public void execute(SchedulableContext context) {

        Date todayDate = Date.today();

        Integer currentYear = todayDate.year();
        Integer currentMonth = todayDate.month();

        Database.executeBatch(
            new LeaveAccrualBatch(currentYear, currentMonth),
            200
        );

        System.debug(
            LoggingLevel.INFO,
            'Monthly Leave Accrual Batch submitted for ' +
            currentYear + '-' + currentMonth
        );
    }
}
