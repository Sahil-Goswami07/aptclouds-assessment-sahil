
public with sharing class LeaveCarryForwardScheduler
    implements Schedulable {

    public void execute(SchedulableContext context) {
        Integer previousYear = Date.today().year() - 1;

        Database.executeBatch(
            new LeaveCarryForwardBatch(previousYear),
            200
        );

        System.debug(
            LoggingLevel.INFO,
            'Carry Forward Batch submitted for year ' + previousYear
        );
    }
}
