public with sharing class LeaveRequestHandler {

    public static void handleBeforeInsert(
        List<Leave_Request__c> newRecords
    ) {
        for (Leave_Request__c request : newRecords) {
            calculateDays(request);
        }
        LeaveOverlapValidator.validateRequests(newRecords);
    }

    public static void handleBeforeUpdate(
        List<Leave_Request__c> newRecords,
        Map<Id, Leave_Request__c> oldMap
    ) {
        for (Leave_Request__c request : newRecords) {

            Leave_Request__c oldRequest =
                oldMap.get(request.Id);

            Boolean datesChanged =
                request.Start_Date__c != oldRequest.Start_Date__c ||
                request.End_Date__c != oldRequest.End_Date__c ||
                request.Is_Half_Day__c != oldRequest.Is_Half_Day__c;

            if (datesChanged) {
                calculateDays(request);
            }
        }
        LeaveOverlapValidator.validateRequests(newRecords);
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
