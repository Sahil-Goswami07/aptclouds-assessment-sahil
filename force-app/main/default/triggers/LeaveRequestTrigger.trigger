
trigger LeaveRequestTrigger on Leave_Request__c (
    before insert,
    before update,
    after insert,
    after update
) {

    
    if (Trigger.isBefore && Trigger.isInsert) {
        LeaveRequestHandler.handleBeforeInsert(
            Trigger.new
        );
    }


    if (Trigger.isBefore && Trigger.isUpdate) {
        LeaveRequestHandler.handleBeforeUpdate(
            Trigger.new,
            Trigger.oldMap
        );
    }

    
    if (Trigger.isAfter && Trigger.isInsert) {
        LeaveBalanceService.syncBalances(
            Trigger.new,
            null
        );
    }

    
    if (Trigger.isAfter && Trigger.isUpdate) {
        LeaveBalanceService.syncBalances(
            Trigger.new,
            Trigger.oldMap
        );
    }
}
