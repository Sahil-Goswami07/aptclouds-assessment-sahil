@IsTest
private class LeaveBalanceValidatorTest {

    @TestSetup
    static void setupData() {
        Employee__c emp =
            LeaveTestDataFactory.createEmployee('Engineering');

        // Second team member keeps availability at 50%.
        LeaveTestDataFactory.createEmployee('Engineering');

        Leave_Type__c type =
            LeaveTestDataFactory.createLeaveType('BAL_TEST');

        LeaveTestDataFactory.createLeaveBalance(
            emp.Id, type.Id, 5
        );
    }

    @IsTest
    static void testSufficientBalance() {
        Employee__c emp = [SELECT Id FROM Employee__c LIMIT 1];
        Leave_Type__c type = [SELECT Id FROM Leave_Type__c LIMIT 1];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 1),
                Date.newInstance(2026, 12, 2),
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
    static void testInsufficientBalance() {
        Employee__c emp = [SELECT Id FROM Employee__c LIMIT 1];
        Leave_Type__c type = [SELECT Id FROM Leave_Type__c LIMIT 1];

        // Six working days requested, but only five are available.
        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 1),
                Date.newInstance(2026, 12, 8),
                'Pending Approval'
            );

        Test.startTest();
        Database.SaveResult result = Database.insert(request, false);
        Test.stopTest();

        System.assertEquals(false, result.isSuccess());

        Boolean foundError = false;
        for (Database.Error err : result.getErrors()) {
            if (err.getMessage().contains('Insufficient leave balance')) {
                foundError = true;
            }
        }

        System.assertEquals(true, foundError);
    }
}