
public with sharing class LeaveOverlapValidator {

    private static final Set<String> ACTIVE_STATUSES =
        new Set<String>{'Pending Approval', 'Approved'};

    public static void validateRequests(
        List<Leave_Request__c> newRecords
    ) {
        Set<Id> employeeIds = new Set<Id>();

        for (Leave_Request__c request : newRecords) {
            if (request.Employee__c != null &&
                request.Start_Date__c != null &&
                request.End_Date__c != null &&
                ACTIVE_STATUSES.contains(request.Status__c)) {

                employeeIds.add(request.Employee__c);
            }
        }

        if (employeeIds.isEmpty()) {
            return;
        }

       
        List<Leave_Request__c> existingRequests = [
            SELECT Id, Employee__c, Start_Date__c,
                   End_Date__c, Status__c
            FROM Leave_Request__c
            WHERE Employee__c IN :employeeIds
            AND Status__c IN :ACTIVE_STATUSES
        ];

    
        for (Leave_Request__c request : newRecords) {

            if (request.Employee__c == null ||
                request.Start_Date__c == null ||
                request.End_Date__c == null ||
                !ACTIVE_STATUSES.contains(request.Status__c)) {
                continue;
            }

            for (Leave_Request__c existing : existingRequests) {

                
                if (request.Id != null &&
                    request.Id == existing.Id) {
                    continue;
                }

                if (request.Employee__c == existing.Employee__c &&
                    overlaps(
                        request.Start_Date__c,
                        request.End_Date__c,
                        existing.Start_Date__c,
                        existing.End_Date__c
                    )) {

                    request.addError(
                        'This employee already has a Pending or Approved leave request for overlapping dates.'
                    );
                    break;
                }
            }
        }

    
        for (Integer i = 0; i < newRecords.size(); i++) {

            Leave_Request__c first = newRecords[i];

            if (!isEligible(first)) {
                continue;
            }

            for (Integer j = i + 1; j < newRecords.size(); j++) {

                Leave_Request__c second = newRecords[j];

                if (!isEligible(second)) {
                    continue;
                }

                if (first.Employee__c == second.Employee__c &&
                    overlaps(
                        first.Start_Date__c,
                        first.End_Date__c,
                        second.Start_Date__c,
                        second.End_Date__c
                    )) {

                    first.addError(
                        'Another leave request for this employee overlaps these dates.'
                    );

                    second.addError(
                        'Another leave request for this employee overlaps these dates.'
                    );
                }
            }
        }
    }

    private static Boolean isEligible(
        Leave_Request__c request
    ) {
        return request.Employee__c != null &&
            request.Start_Date__c != null &&
            request.End_Date__c != null &&
            ACTIVE_STATUSES.contains(request.Status__c);
    }

    private static Boolean overlaps(
        Date newStart,
        Date newEnd,
        Date existingStart,
        Date existingEnd
    ) {
        return newStart <= existingEnd &&
               newEnd >= existingStart;
    }
}
