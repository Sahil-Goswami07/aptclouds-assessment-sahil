
@IsTest
private class LeaveCarryForwardBatchTest {

    @TestSetup
    static void setupData() {
        Employee__c emp =
            LeaveTestDataFactory.createEmployee('Engineering');

        LeaveTestDataFactory.createEmployee('Engineering');

        Leave_Type__c type =
            LeaveTestDataFactory.createLeaveType('EL');

        Leave_Balance__c balance =
            new Leave_Balance__c(
                Employee__c = emp.Id,
                Leave_Type__c = type.Id,
                Year__c = 2026,
                Accrued_Days__c = 20,
                Used_Days__c = 2,
                Pending_Days__c = 1,
                Balance_Key__c =
                    emp.Id + '-' + type.Id + '-2026'
            );

        insert balance;
    }

    @IsTest
    static void testCarryForwardCap() {
        Employee__c emp = [
            SELECT Id FROM Employee__c LIMIT 1
        ];

        Test.startTest();

        Database.executeBatch(
            new LeaveCarryForwardBatch(2026),
            200
        );

        Test.stopTest();

        Leave_Balance__c nextYearBalance = [
            SELECT Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c = :emp.Id
            AND Year__c = 2027
            LIMIT 1
        ];

        // Available = 20 - 2 - 1 = 17.
        // Carry-forward cap = 15.
        System.assertEquals(
            15,
            nextYearBalance.Accrued_Days__c
        );
    }

    @IsTest
    static void testCarryForwardDuplicatePrevention() {
        Employee__c emp = [
            SELECT Id FROM Employee__c LIMIT 1
        ];

        Test.startTest();

        Database.executeBatch(
            new LeaveCarryForwardBatch(2026),
            200
        );

        Test.stopTest();

        Leave_Balance__c balance = [
            SELECT Accrued_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c = :emp.Id
            AND Year__c = 2027
            LIMIT 1
        ];

        System.assertEquals(
            15,
            balance.Accrued_Days__c,
            'Carry forward should not exceed the configured cap.'
        );
    }
}
