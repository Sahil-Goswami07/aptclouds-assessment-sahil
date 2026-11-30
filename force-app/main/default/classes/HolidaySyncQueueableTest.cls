
@IsTest
private class HolidaySyncQueueableTest {

    // Configurable mock response for Calendarific API
    private class CalendarificMock implements HttpCalloutMock {

        private Integer statusCode;
        private String responseBody;

        CalendarificMock(Integer code, String body) {
            statusCode = code;
            responseBody = body;
        }

        public HttpResponse respond(HttpRequest request) {

            System.assertEquals(
                'GET',
                request.getMethod(),
                'API request should use GET method.'
            );

            System.assertEquals(
                'callout:Calendarific_API',
                request.getEndpoint(),
                'Queueable should use the Calendarific Named Credential.'
            );

            HttpResponse response = new HttpResponse();
            response.setStatusCode(statusCode);
            response.setBody(responseBody);
            return response;
        }
    }

    private static String successfulResponse() {
        return '{"response":{"holidays":[' +
            '{"name":"Republic Day","date":{"iso":"2027-01-26"},' +
            '"type":["National holiday"]},' +
            '{"name":"Holi","date":{"iso":"2027-03-22"},' +
            '"type":["National holiday"]},' +
            '{"name":"Local Festival","date":{"iso":"2027-04-10"},' +
            '"type":["Observance"]},' +
            '{"name":"Missing Type","date":{"iso":"2027-05-01"},' +
            '"type":[]}' +
        ']}}';
    }

    @IsTest
    static void testSuccessfulHolidaySync() {

        Test.setMock(
            HttpCalloutMock.class,
            new CalendarificMock(200, successfulResponse())
        );

        Test.startTest();
        System.enqueueJob(new HolidaySyncQueueable(2027));
        Test.stopTest();

        List<Holiday__c> holidays = [
            SELECT Name, Holiday_Date__c, Country_Code__c, External_ID__c
            FROM Holiday__c
            WHERE Country_Code__c = 'IN'
        ];

        System.assertEquals(
            2,
            holidays.size(),
            'Only national holidays should be inserted.'
        );

        Set<String> holidayNames = new Set<String>();
        for (Holiday__c holiday : holidays) {
            holidayNames.add(holiday.Name);

            System.assertEquals('IN', holiday.Country_Code__c);
            System.assertNotEquals(null, holiday.External_ID__c);
        }

        System.assert(holidayNames.contains('Republic Day'));
        System.assert(holidayNames.contains('Holi'));
        System.assert(!holidayNames.contains('Local Festival'));
    }

    @IsTest
    static void testDuplicateSyncUpdatesExistingHoliday() {

        String externalKey =
            'IN-2027-01-26-republicday';

        insert new Holiday__c(
            Name = 'Old Republic Day',
            Holiday_Date__c = Date.newInstance(2027, 1, 26),
            Country_Code__c = 'IN',
            External_ID__c = externalKey
        );

        Test.setMock(
            HttpCalloutMock.class,
            new CalendarificMock(200, successfulResponse())
        );

        Test.startTest();
        System.enqueueJob(new HolidaySyncQueueable(2027));
        Test.stopTest();

        List<Holiday__c> matchingHolidays = [
            SELECT Id, Name, External_ID__c
            FROM Holiday__c
            WHERE External_ID__c = :externalKey
        ];

        System.assertEquals(
            1,
            matchingHolidays.size(),
            'Upsert should not create a duplicate holiday.'
        );

        System.assertEquals(
            'Republic Day',
            matchingHolidays[0].Name,
            'Existing holiday should be updated.'
        );
    }

    @IsTest
    static void testHttpFailureCreatesErrorLog() {

        Test.setMock(
            HttpCalloutMock.class,
            new CalendarificMock(
                500,
                '{"message":"Internal Server Error"}'
            )
        );

        Test.startTest();
        System.enqueueJob(new HolidaySyncQueueable(2027));
        Test.stopTest();

        List<Error_Log__c> logs = [
            SELECT Error_Message__c, Error_Type__c, Source__c, Status__c
            FROM Error_Log__c
            WHERE Source__c = 'HolidaySyncQueueable'
        ];

        System.assertEquals(
            1,
            logs.size(),
            'HTTP failure should create an error log.'
        );

        System.assertEquals('Callout', logs[0].Error_Type__c);
        System.assertEquals('New', logs[0].Status__c);
        System.assert(
            logs[0].Error_Message__c.contains('500'),
            'Error log should contain the HTTP status code.'
        );
    }

    @IsTest
    static void testMalformedJsonCreatesErrorLog() {

        Test.setMock(
            HttpCalloutMock.class,
            new CalendarificMock(200, 'INVALID JSON')
        );

        Test.startTest();
        System.enqueueJob(new HolidaySyncQueueable(2027));
        Test.stopTest();

        List<Error_Log__c> logs = [
            SELECT Error_Message__c, Error_Type__c, Source__c
            FROM Error_Log__c
            WHERE Source__c = 'HolidaySyncQueueable'
        ];

        System.assertEquals(
            1,
            logs.size(),
            'Malformed JSON should be caught and logged.'
        );

        System.assertEquals('Apex', logs[0].Error_Type__c);
        System.assert(
            !String.isBlank(logs[0].Error_Message__c),
            'Error message should be recorded.'
        );
    }

    @IsTest
    static void testEmptyHolidayResponseDoesNotInsertRecords() {

        String emptyResponse =
            '{"response":{"holidays":[]}}';

        Test.setMock(
            HttpCalloutMock.class,
            new CalendarificMock(200, emptyResponse)
        );

        Test.startTest();
        System.enqueueJob(new HolidaySyncQueueable(2027));
        Test.stopTest();

        Integer holidayCount = [
            SELECT COUNT()
            FROM Holiday__c
            WHERE Country_Code__c = 'IN'
        ];

        System.assertEquals(
            0,
            holidayCount,
            'No records should be inserted for an empty API response.'
        );
    }
}
