
@IsTest
private class LeaveDaysCalculatorTest {

    @IsTest
    static void testWeekdays() {
        // Monday to Friday
        Decimal result = LeaveDaysCalculator.calculateWorkingDays(
            Date.newInstance(2026, 11, 30),
            Date.newInstance(2026, 12, 4),
            false
        );

        System.assertEquals(5, result);
    }

    @IsTest
    static void testWeekendExcluded() {
        // Saturday to Sunday
        Decimal result = LeaveDaysCalculator.calculateWorkingDays(
            Date.newInstance(2026, 11, 28),
            Date.newInstance(2026, 11, 29),
            false
        );

        System.assertEquals(0, result);
    }

    @IsTest
    static void testHolidayExcluded() {
        Date holidayDate = Date.newInstance(2026, 12, 1);
        LeaveTestDataFactory.createHoliday(holidayDate);

        Test.startTest();
        Decimal result = LeaveDaysCalculator.calculateWorkingDays(
            Date.newInstance(2026, 11, 30),
            Date.newInstance(2026, 12, 2),
            false
        );
        Test.stopTest();

        System.assertEquals(2, result);
    }

    @IsTest
    static void testHalfDay() {
        Decimal result = LeaveDaysCalculator.calculateWorkingDays(
            Date.newInstance(2026, 11, 30),
            Date.newInstance(2026, 11, 30),
            true
        );

        System.assertEquals(0.5, result);
    }

    @IsTest
    static void testInvalidDateRange() {
        try {
            LeaveDaysCalculator.calculateWorkingDays(
                Date.newInstance(2026, 12, 4),
                Date.newInstance(2026, 11, 30),
                false
            );

            System.assert(false, 'Expected exception was not thrown.');
        } catch (IllegalArgumentException e) {
            System.assert(e.getMessage().contains('End Date'));
        }
    }

    @IsTest
    static void testNullDates() {
        try {
            LeaveDaysCalculator.calculateWorkingDays(null, null, false);

            System.assert(false, 'Expected exception was not thrown.');
        } catch (IllegalArgumentException e) {
            System.assert(e.getMessage().contains('required'));
        }
    }
}
