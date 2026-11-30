
@IsTest
private class TeamAvailabilityValidatorTest {

    @TestSetup
    static void setupData() {

        // Create four active employees under the same manager.
        List<Employee__c> employees = new List<Employee__c>();

        for (Integer i = 0; i < 4; i++) {
            employees.add(
                LeaveTestDataFactory.createEmployee('Engineering')
            );
        }

        Leave_Type__c type =
            LeaveTestDataFactory.createLeaveType('TEAM_EL');

        // Create balance for every employee.
        for (Employee__c emp : employees) {
            LeaveTestDataFactory.createLeaveBalance(
                emp.Id,
                type.Id,
                20
            );
        }
    }

    // Scenario 1: Exactly 50% availability should be allowed.
    @IsTest
    static void testAvailabilityAtFiftyPercent() {

        List<Employee__c> employees = [
            SELECT Id FROM Employee__c
        ];

        Leave_Type__c type = [
            SELECT Id FROM Leave_Type__c LIMIT 1
        ];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                employees[0].Id,
                type.Id,
                Date.newInstance(2026, 12, 1),
                Date.newInstance(2026, 12, 2),
                'Pending Approval'
            );

        Test.startTest();

        Database.SaveResult result =
            Database.insert(request, false);

        Test.stopTest();

        System.assertEquals(
            true,
            result.isSuccess(),
            result.isSuccess()
                ? ''
                : result.getErrors()[0].getMessage()
        );
    }

    // Scenario 2: 25% availability should be rejected.
    @IsTest
    static void testAvailabilityBelowFiftyPercent() {

        List<Employee__c> employees = [
            SELECT Id FROM Employee__c
        ];

        Leave_Type__c type = [
            SELECT Id FROM Leave_Type__c LIMIT 1
        ];

        List<Leave_Request__c> requests =
            new List<Leave_Request__c>();

        // Three different employees request leave.
        for (Integer i = 0; i < 3; i++) {

            requests.add(
                LeaveTestDataFactory.createLeaveRequest(
                    employees[i].Id,
                    type.Id,
                    Date.newInstance(2026, 12, 7),
                    Date.newInstance(2026, 12, 8),
                    'Pending Approval'
                )
            );
        }

        Test.startTest();

        Database.SaveResult[] results =
            Database.insert(requests, false);

        Test.stopTest();

        Boolean availabilityErrorFound = false;

        for (Database.SaveResult result : results) {

            if (!result.isSuccess()) {

                for (Database.Error err : result.getErrors()) {

                    if (
                        err.getMessage().contains('team availability')
                    ) {
                        availabilityErrorFound = true;
                    }
                }
            }
        }

        System.assertEquals(
            true,
            availabilityErrorFound,
            'Expected team availability validation error.'
        );
    }
}
