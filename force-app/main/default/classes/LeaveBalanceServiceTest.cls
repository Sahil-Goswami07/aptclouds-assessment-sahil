
@IsTest
private class LeaveBalanceServiceTest {

    @TestSetup
    static void setupData() {
        Employee__c emp =
            LeaveTestDataFactory.createEmployee('Engineering');

        LeaveTestDataFactory.createEmployee('Engineering');

        Leave_Type__c type =
            LeaveTestDataFactory.createLeaveType('SERVICE_EL');

        LeaveTestDataFactory.createLeaveBalance(
            emp.Id, type.Id, 20
        );
    }

    @IsTest
    static void testPendingLeaveUpdatesBalance() {
        Employee__c emp = [SELECT Id FROM Employee__c LIMIT 1];
        Leave_Type__c type = [SELECT Id FROM Leave_Type__c LIMIT 1];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 1),
                Date.newInstance(2026, 12, 2),
                'Pending Approval'
            );

        insert request;

        Leave_Balance__c balance = [
            SELECT Pending_Days__c, Used_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c = :emp.Id
            LIMIT 1
        ];

        System.assertEquals(2, balance.Pending_Days__c);
        System.assertEquals(0, balance.Used_Days__c);
    }

    @IsTest
    static void testPendingToApproved() {
        Employee__c emp = [SELECT Id FROM Employee__c LIMIT 1];
        Leave_Type__c type = [SELECT Id FROM Leave_Type__c LIMIT 1];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 7),
                Date.newInstance(2026, 12, 8),
                'Pending Approval'
            );

        insert request;

        request.Status__c = 'Approved';
        update request;

        Leave_Balance__c balance = [
            SELECT Pending_Days__c, Used_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c = :emp.Id
            LIMIT 1
        ];

        System.assertEquals(0, balance.Pending_Days__c);
        System.assertEquals(2, balance.Used_Days__c);
    }

    @IsTest
    static void testPendingToRejected() {
        Employee__c emp = [SELECT Id FROM Employee__c LIMIT 1];
        Leave_Type__c type = [SELECT Id FROM Leave_Type__c LIMIT 1];

        Leave_Request__c request =
            LeaveTestDataFactory.createLeaveRequest(
                emp.Id, type.Id,
                Date.newInstance(2026, 12, 7),
                Date.newInstance(2026, 12, 8),
                'Pending Approval'
            );

        insert request;

        request.Status__c = 'Rejected';
        update request;

        Leave_Balance__c balance = [
            SELECT Pending_Days__c, Used_Days__c
            FROM Leave_Balance__c
            WHERE Employee__c = :emp.Id
            LIMIT 1
        ];

        System.assertEquals(0, balance.Pending_Days__c);
        System.assertEquals(0, balance.Used_Days__c);
    }

@IsTest
static void testBulkPendingToApproved200Records() {

    Leave_Type__c type = [
        SELECT Id
        FROM Leave_Type__c
        WHERE Leave_Code__c = 'SERVICE_EL'
        LIMIT 1
    ];

    // Create 400 employees for 50% team availability.
    List<Employee__c> employees = new List<Employee__c>();

    for (Integer i = 0; i < 400; i++) {

        Employee__c emp = new Employee__c();

        emp.Active__c = true;
        emp.Department__c = 'Engineering';
        emp.Designation__c = 'Developer';
        emp.Email__c = 'bulkupdate' + i + '@test.com';
        emp.Joining_Date__c = Date.today().addYears(-1);
        emp.User__c = UserInfo.getUserId();
        emp.Manager__c = UserInfo.getUserId();

        employees.add(emp);
    }

    insert employees;

    // Create balances.
    List<Leave_Balance__c> balances =
        new List<Leave_Balance__c>();

    for (Employee__c emp : employees) {

        Leave_Balance__c balance = new Leave_Balance__c();

        balance.Employee__c = emp.Id;
        balance.Leave_Type__c = type.Id;
        balance.Year__c = Date.today().year();
        balance.Accrued_Days__c = 10;
        balance.Used_Days__c = 0;
        balance.Pending_Days__c = 0;

        balance.Balance_Key__c =
            String.valueOf(emp.Id) + '-' +
            String.valueOf(type.Id) + '-' +
            String.valueOf(Date.today().year());

        balances.add(balance);
    }

    insert balances;

    // Find next weekday.
    Date leaveDate = Date.today().addDays(1);

    for (Integer i = 0; i < 7; i++) {

        Integer dayNumber = Integer.valueOf(
            Datetime.newInstance(
                leaveDate,
                Time.newInstance(12, 0, 0, 0)
            ).format('u')
        );

        if (dayNumber >= 1 && dayNumber <= 5) {
            break;
        }

        leaveDate = leaveDate.addDays(1);
    }

    // Create 200 pending requests.
    List<Leave_Request__c> requests =
        new List<Leave_Request__c>();

    for (Integer i = 0; i < 200; i++) {

        requests.add(
            LeaveTestDataFactory.createLeaveRequest(
                employees[i].Id,
                type.Id,
                leaveDate,
                leaveDate,
                'Pending Approval'
            )
        );
    }

    Test.startTest();

    insert requests;

    // Change all 200 requests to Approved.
    for (Leave_Request__c request : requests) {
        request.Status__c = 'Approved';
    }

    Database.SaveResult[] results =
        Database.update(requests, false);

    Test.stopTest();

    Integer successCount = 0;

    for (Database.SaveResult result : results) {

        if (result.isSuccess()) {
            successCount++;
        } else {
            for (Database.Error error : result.getErrors()) {
                System.debug(
                    LoggingLevel.ERROR,
                    error.getMessage()
                );
            }
        }
    }

    System.assertEquals(
        200,
        successCount,
        'All 200 requests should be approved.'
    );

    // Verify balance totals.
    AggregateResult[] totals = [
        SELECT SUM(Pending_Days__c) pendingTotal,
               SUM(Used_Days__c) usedTotal
        FROM Leave_Balance__c
        WHERE Employee__c IN :employees
    ];

    Decimal pendingTotal =
        (Decimal) totals[0].get('pendingTotal');

    Decimal usedTotal =
        (Decimal) totals[0].get('usedTotal');

    System.assertEquals(
        Decimal.valueOf('0'),
        pendingTotal,
        'Pending balance should become zero.'
    );

    System.assertEquals(
        Decimal.valueOf('200'),
        usedTotal,
        'Used balance should become 200.'
    );
}

}
