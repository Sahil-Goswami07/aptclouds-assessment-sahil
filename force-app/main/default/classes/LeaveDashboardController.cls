
public with sharing class LeaveDashboardController {

    public class DashboardData {
        @AuraEnabled public Employee__c employee;
        @AuraEnabled public List<Leave_Balance__c> balances;
        @AuraEnabled public List<Leave_Request__c> requests;
    }

    @AuraEnabled(cacheable=true)
    public static DashboardData getDashboardData() {

        DashboardData result = new DashboardData();

        // Find logged-in employee
        List<Employee__c> employees = [
            SELECT Id, Name, Department__c, Designation__c, Email__c
            FROM Employee__c
            WHERE User__c = :UserInfo.getUserId()
            AND Active__c = true
            WITH USER_MODE
            LIMIT 1
        ];

        if (employees.isEmpty()) {
            throw new AuraHandledException(
                'No active Employee record is linked to your user.'
            );
        }

        result.employee = employees[0];

       
        Integer currentYear = Date.today().year();

        result.balances = [
            SELECT Id, Leave_Type__r.Name,
       Leave_Type__r.Leave_Code__c,
       Accrued_Days__c,
       Used_Days__c,
       Pending_Days__c,
       Available_Days__c
FROM Leave_Balance__c
WHERE Employee__c = :result.employee.Id
AND Year__c = :currentYear
WITH USER_MODE
ORDER BY Leave_Type__r.Name
        ];

        // Latest five leave requests
        result.requests = [
            SELECT Id, Name, Leave_Type__r.Name,
                   Start_Date__c, End_Date__c,
                   Working_Days__c, Status__c
            FROM Leave_Request__c
            WHERE Employee__c = :result.employee.Id
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 5
        ];

        return result;
    }
}
