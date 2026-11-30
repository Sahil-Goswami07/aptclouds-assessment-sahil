
public with sharing class TeamAvailabilityController {

    public class TeamData {
        @AuraEnabled public String department;
        @AuraEnabled public Integer totalEmployees;
        @AuraEnabled public Integer onLeave;
        @AuraEnabled public Integer available;
        @AuraEnabled public List<EmployeeStatus> employees;
    }

    public class EmployeeStatus {
        @AuraEnabled public Id employeeId;
        @AuraEnabled public String employeeName;
        @AuraEnabled public String leaveStatus;
        @AuraEnabled public String leaveType;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date endDate;
    }

    @AuraEnabled
    public static TeamData getAvailability() {

        Date today = Date.today();

        // Find current employee
        List<Employee__c> currentEmployees = [
            SELECT Id, Department__c, Manager__c
            FROM Employee__c
            WHERE User__c = :UserInfo.getUserId()
            AND Active__c = true
            WITH USER_MODE
            LIMIT 1
        ];

        if (currentEmployees.isEmpty()) {
            throw new AuraHandledException(
                'No active Employee record found.'
            );
        }

        Employee__c currentEmployee = currentEmployees[0];

        if (currentEmployee.Manager__c == null) {
            throw new AuraHandledException(
                'Manager is not assigned to your Employee record.'
            );
        }

        // Find active employees reporting to same manager
        List<Employee__c> team = [
    SELECT Id, Name, Department__c
    FROM Employee__c
    WHERE Manager__c = :currentEmployee.Manager__c
    AND Department__c = :currentEmployee.Department__c
    AND Active__c = true
    WITH USER_MODE
    ORDER BY Name
];

        Set<Id> employeeIds = new Set<Id>();
        Map<Id, EmployeeStatus> employeeMap =
            new Map<Id, EmployeeStatus>();

        TeamData result = new TeamData();
        result.department = currentEmployee.Department__c;
        result.employees = new List<EmployeeStatus>();

        for (Employee__c emp : team) {
            employeeIds.add(emp.Id);

            EmployeeStatus row = new EmployeeStatus();
            row.employeeId = emp.Id;
            row.employeeName = emp.Name;
            row.leaveStatus = 'Available';

            employeeMap.put(emp.Id, row);
            result.employees.add(row);
        }

        // Find approved leaves covering today
        if (!employeeIds.isEmpty()) {
            for (Leave_Request__c request : [
                SELECT Employee__c, Leave_Type__r.Name,
                       Start_Date__c, End_Date__c
                FROM Leave_Request__c
                WHERE Employee__c IN :employeeIds
                AND Status__c = 'Approved'
                AND Start_Date__c <= :today
                AND End_Date__c >= :today
                WITH USER_MODE
                ORDER BY Start_Date__c DESC
            ]) {
                EmployeeStatus row = employeeMap.get(request.Employee__c);

                if (row != null && row.leaveStatus == 'Available') {
                    row.leaveStatus = 'On Leave';
                    row.leaveType = request.Leave_Type__r.Name;
                    row.startDate = request.Start_Date__c;
                    row.endDate = request.End_Date__c;
                }
            }
        }

        // Calculate summary
        result.totalEmployees = result.employees.size();
        result.onLeave = 0;

        for (EmployeeStatus row : result.employees) {
            if (row.leaveStatus == 'On Leave') {
                result.onLeave++;
            }
        }

        result.available = result.totalEmployees - result.onLeave;

        return result;
    }
}
