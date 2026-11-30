@IsTest
private class LeaveAccrualBatchTest {

    @TestSetup
    static void setupData() {
        Employee__c emp =
            LeaveTestDataFactory.createEmployee('Engineering');

        LeaveTestDataFactory.createEmployee('Engineering');

        Leave_Type__c type =
            LeaveTestDataFactory.createLeaveType('EL');

        LeaveTestDataFactory.createLeaveBalance(
            emp.Id, type.Id, 0
        );
    }

    @IsTest
    static void testMonthlyAccrual() {
        Employee__c emp = [
            SELECT Id FROM Employee__c LIMIT 1
        ];

        Leave_Balance__c balance = [
            SELECT Id, Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c = :emp.Id
            LIMIT 1
        ];

        Test.startTest();
        Database.executeBatch(
            new LeaveAccrualBatch(2026, 11), 200
        );
        Test.stopTest();

        balance = [
            SELECT Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Id = :balance.Id
        ];

        System.assertEquals(
            1.5,
            balance.Accrued_Days__c,
            'Monthly accrual should be 1.5 days.'
        );
    }

    @IsTest
static void testDuplicateAccrualPrevention() {
    Employee__c emp = [
        SELECT Id FROM Employee__c LIMIT 1
    ];

    Test.startTest();
    Database.executeBatch(
        new LeaveAccrualBatch(2026, 11), 200
    );
    Test.stopTest();

    // Run the same batch again in the same test transaction.
    Database.executeBatch(
        new LeaveAccrualBatch(2026, 11), 200
    );

    Leave_Balance__c balance = [
        SELECT Accrued_Days__c
        FROM Leave_Balance__c
        WHERE Employee__c = :emp.Id
        LIMIT 1
    ];

    System.assertEquals(1.5, balance.Accrued_Days__c);
}
}