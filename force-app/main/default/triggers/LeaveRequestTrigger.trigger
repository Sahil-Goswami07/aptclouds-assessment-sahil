
trigger LeaveRequestTrigger on Leave_Request__c (
    before insert,
    before update,
    after insert,
    after update
) {
    if (Trigger.isBefore) {

        if (Trigger.isInsert) {

            LeaveRequestHandler.handleBeforeInsert(
                Trigger.new
            );

            LeaveBalanceValidator.validateBalance(
                Trigger.new,
                null
            );
        }

        if (Trigger.isUpdate) {

            LeaveRequestHandler.handleBeforeUpdate(
                Trigger.new,
                Trigger.oldMap
            );

            LeaveBalanceValidator.validateBalance(
                Trigger.new,
                Trigger.oldMap
            );
        }
    }

    if (Trigger.isAfter) {

        if (Trigger.isInsert) {
            LeaveBalanceService.syncBalances(
                Trigger.new,
                null
            );
        }

        if (Trigger.isUpdate) {
            LeaveBalanceService.syncBalances(
                Trigger.new,
                Trigger.oldMap
            );
        }
    }
}
