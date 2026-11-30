
@IsTest
private class LeaveOverlapValidatorTest {

    
@TestSetup
static void setupData() {
    Employee__c emp =
        LeaveTestDataFactory.createEmployee('Engineering');

    // Add another active employee to the same manager's team.
    LeaveTestDataFactory.createEmployee('Engineering');

    Leave_Type__c type =
        LeaveTestDataFactory.createLeaveType('TEST_EL');

    LeaveTestDataFactory.createLeaveBalance(
        emp.Id, type.Id, 20
    );

    Leave_Request__c existingRequest =
        LeaveTestDataFactory.createLeaveRequest(
            emp.Id, type.Id,
            Date.newInstance(2026, 12, 1),
            Date.newInstance(2026, 12, 2),
            'Pending Approval'
        );

    insert existingRequest;
}


    @IsTest
    static void testOverlappingRequestRejected() {
        Employee__c emp = [
            SELECT Id FROM Employee__c LIMIT 1
        ];
        Leave_Type__c type = [
            SELECT Id FROM Leave_Type__c LIMIT 1
        ];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 2),
                Date.newInstance(2026, 12, 4),
                'Pending Approval'
            );

        Test.startTest();
        Database.SaveResult result = Database.insert(request, false);
        Test.stopTest();

        System.assertEquals(false, result.isSuccess());
        System.assert(
            result.getErrors()[0].getMessage().contains('overlapping')
        );
    }

    @IsTest
    static void testNonOverlappingRequestAllowed() {
        Employee__c emp = [
            SELECT Id FROM Employee__c LIMIT 1
        ];
        Leave_Type__c type = [
            SELECT Id FROM Leave_Type__c LIMIT 1
        ];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 7),
                Date.newInstance(2026, 12, 8),
                'Pending Approval'
            );

        Test.startTest();
        Database.SaveResult result = Database.insert(request, false);
        Test.stopTest();

        System.assertEquals(
            true, result.isSuccess(),
            result.isSuccess() ? '' : result.getErrors()[0].getMessage()
        );
    }

    @IsTest
    static void testRejectedStatusDoesNotBlockOverlap() {
        Employee__c emp = [
            SELECT Id FROM Employee__c LIMIT 1
        ];
        Leave_Type__c type = [
            SELECT Id FROM Leave_Type__c LIMIT 1
        ];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 1),
                Date.newInstance(2026, 12, 2),
                'Rejected'
            );

        Test.startTest();
        Database.SaveResult result = Database.insert(request, false);
        Test.stopTest();

        System.assertEquals(
            true, result.isSuccess(),
            result.isSuccess() ? '' : result.getErrors()[0].getMessage()
        );
    }
}
