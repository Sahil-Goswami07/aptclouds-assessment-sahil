
@IsTest
private class LeaveRequestBulkTest {

    // Set Name only when Name field is Text.
    private static void setNameIfText(
        SObject record,
        String value
    ) {
        Schema.DescribeFieldResult nameField =
            record.getSObjectType()
                .getDescribe()
                .fields.getMap()
                .get('Name')
                .getDescribe();

        if (nameField.getType() == Schema.DisplayType.String) {
            record.put('Name', value);
        }
    }

    // Get the next Monday-Friday date.
    private static Date getNextWorkingDay() {

        Date candidate = Date.today().addDays(1);

        for (Integer i = 0; i < 7; i++) {

            String dayNumber = Datetime.newInstance(
                candidate,
                Time.newInstance(12, 0, 0, 0)
            ).format('u');

            Integer day = Integer.valueOf(dayNumber);

            // Monday = 1, Friday = 5
            if (day >= 1 && day <= 5) {
                return candidate;
            }

            candidate = candidate.addDays(1);
        }

        return candidate;
    }

    @IsTest
    static void testBulkInsert200LeaveRequests() {

        // 1. Create Leave Type
        Leave_Type__c leaveType = new Leave_Type__c();

        setNameIfText(leaveType, 'Bulk Test Leave');

        leaveType.Active__c = true;
        leaveType.Is_Paid__c = true;
        leaveType.Leave_Code__c = 'BULK';

        insert leaveType;

        // 2. Create 400 active employees.
        // All employees belong to the same manager.
        List<Employee__c> employees =
            new List<Employee__c>();

        for (Integer i = 0; i < 400; i++) {

            Employee__c emp = new Employee__c();

            setNameIfText(
                emp,
                'Bulk Employee ' + i
            );

            emp.Active__c = true;
            emp.Department__c = 'Engineering';
            emp.Designation__c = 'Developer';
            emp.Email__c = 'bulkemployee' + i + '@test.com';
            emp.Joining_Date__c = Date.today().addYears(-1);
            emp.User__c = UserInfo.getUserId();
            emp.Manager__c = UserInfo.getUserId();

            employees.add(emp);
        }

        insert employees;

        // 3. Create leave balance for all employees.
        List<Leave_Balance__c> balances =
            new List<Leave_Balance__c>();

        for (Employee__c emp : employees) {

            Leave_Balance__c balance =
                new Leave_Balance__c();

            balance.Employee__c = emp.Id;
            balance.Leave_Type__c = leaveType.Id;
            balance.Year__c = Date.today().year();
            balance.Accrued_Days__c = 10;
            balance.Used_Days__c = 0;
            balance.Pending_Days__c = 0;

            balance.Balance_Key__c =
                String.valueOf(emp.Id) + '-' +
                String.valueOf(leaveType.Id) + '-' +
                String.valueOf(Date.today().year());

            balances.add(balance);
        }

        insert balances;

        // 4. Map Employee to Leave Balance.
        Map<Id, Id> balanceByEmployee =
            new Map<Id, Id>();

        for (Leave_Balance__c balance : balances) {

            balanceByEmployee.put(
                balance.Employee__c,
                balance.Id
            );
        }

        // 5. Prepare 200 leave requests.
        Date leaveDate = getNextWorkingDay();

        List<Leave_Request__c> requests =
            new List<Leave_Request__c>();

        Set<Id> applicantEmployeeIds =
            new Set<Id>();

        for (Integer i = 0; i < 200; i++) {

            Employee__c emp = employees[i];

            Leave_Request__c request =
                LeaveTestDataFactory.createLeaveRequest(
                    emp.Id,
                    leaveType.Id,
                    leaveDate,
                    leaveDate,
                    'Pending Approval'
                );

            // Factory returns an unsaved request.
            requests.add(request);

            applicantEmployeeIds.add(emp.Id);
        }

        // 6. Bulk insert all 200 requests.
        Test.startTest();

        Database.SaveResult[] results =
            Database.insert(requests, false);

        Test.stopTest();

        // 7. Verify insertion results.
        Integer successCount = 0;
        Integer failureCount = 0;

        for (Database.SaveResult result : results) {

            if (result.isSuccess()) {

                successCount++;

            } else {

                failureCount++;

                for (Database.Error error : result.getErrors()) {

                    System.debug(
                        LoggingLevel.ERROR,
                        'Bulk request failure: ' +
                        error.getMessage()
                    );
                }
            }
        }

        System.assertEquals(
            200,
            successCount,
            'All 200 leave requests should be inserted.'
        );

        System.assertEquals(
            0,
            failureCount,
            'No leave request should fail.'
        );

        // 8. Verify 200 pending requests exist.
        Integer insertedCount = [
            SELECT COUNT()
            FROM Leave_Request__c
            WHERE Employee__c IN :applicantEmployeeIds
            AND Status__c = 'Pending Approval'
        ];

        System.assertEquals(
            200,
            insertedCount,
            'Exactly 200 pending requests should exist.'
        );

        // 9. Verify total pending balance.
        AggregateResult[] balanceResults = [
            SELECT SUM(Pending_Days__c) totalPending
            FROM Leave_Balance__c
            WHERE Employee__c IN :applicantEmployeeIds
        ];

        Decimal totalPending =
            (Decimal) balanceResults[0].get('totalPending');

        System.assertEquals(
            Decimal.valueOf('200'),
            totalPending,
            'Total pending leave days should equal 200.'
        );
    }
}
