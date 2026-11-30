@IsTest
public class LeaveTestDataFactory {

    // Set Name only when the object's Name field is text.
    private static void setName(SObject record, String value) {
        Schema.DescribeFieldResult nameField =
            record.getSObjectType().getDescribe()
                .fields.getMap().get('Name').getDescribe();

        if (nameField.getType() == Schema.DisplayType.String) {
            record.put('Name', value);
        }
    }

    public static Employee__c createEmployee(String department) {
        Employee__c emp = new Employee__c();

        setName(emp, 'Test Employee');

        emp.Active__c = true;
        emp.Department__c = department;
        emp.Designation__c = 'Developer';
        emp.Email__c = 'employee@test.com';
        emp.Joining_Date__c = Date.today().addYears(-1);
        emp.User__c = UserInfo.getUserId();
        emp.Manager__c = UserInfo.getUserId();

        insert emp;
        return emp;
    }

    public static Leave_Type__c createLeaveType(String code) {
        Leave_Type__c leaveType = new Leave_Type__c();

        setName(leaveType, 'Test Leave ' + code);

        leaveType.Active__c = true;
        leaveType.Is_Paid__c = true;
        leaveType.Leave_Code__c = code;

        insert leaveType;
        return leaveType;
    }

    public static Leave_Balance__c createLeaveBalance(
        Id employeeId,
        Id leaveTypeId,
        Decimal accruedDays
    ) {
        Leave_Balance__c balance = new Leave_Balance__c();

        balance.Employee__c = employeeId;
        balance.Leave_Type__c = leaveTypeId;
        balance.Year__c = Date.today().year();
        balance.Accrued_Days__c = accruedDays;
        balance.Used_Days__c = 0;
        balance.Pending_Days__c = 0;
        balance.Balance_Key__c =
            String.valueOf(employeeId) + '-' +
            String.valueOf(leaveTypeId) + '-' +
            String.valueOf(Date.today().year());

        insert balance;
        return balance;
    }

    // Returns an unsaved request.
    // Insert it in the test to execute the trigger.
    public static Leave_Request__c createLeaveRequest(
        Id employeeId,
        Id leaveTypeId,
        Date startDate,
        Date endDate,
        String status
    ) {
        Leave_Request__c request = new Leave_Request__c();

        request.Employee__c = employeeId;
        request.Leave_Type__c = leaveTypeId;
        request.Start_Date__c = startDate;
        request.End_Date__c = endDate;
        request.Status__c = status;
        request.Is_Half_Day__c = false;
        request.Reason__c = 'Test leave';
        request.Manager__c = UserInfo.getUserId();
        request.Approver__c = UserInfo.getUserId();

        return request;
    }

    public static Holiday__c createHoliday(Date holidayDate) {
        Holiday__c holiday = new Holiday__c();

        setName(holiday, 'Test Holiday');

        holiday.Holiday_Date__c = holidayDate;
        holiday.Country_Code__c = 'IN';
        holiday.External_ID__c = 'TEST-' + String.valueOf(holidayDate);

        insert holiday;
        return holiday;
    }
}