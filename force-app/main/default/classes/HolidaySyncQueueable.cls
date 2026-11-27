
public class HolidaySyncQueueable
    implements Queueable, Database.AllowsCallouts {

    private Integer holidayYear;

    public HolidaySyncQueueable(Integer yearValue) {
        holidayYear = yearValue;
    }

    public void execute(QueueableContext context) {

        try {
            HttpRequest request = new HttpRequest();

            request.setEndpoint('callout:Calendarific_API');

            request.setMethod('GET');
            request.setTimeout(120000);
            request.setHeader('Accept', 'application/json');

            Http http = new Http();
            HttpResponse response = http.send(request);

            if (response.getStatusCode() != 200) {
                logError(
                    'Calendarific returned HTTP ' +
                    response.getStatusCode() +
                    '. Response: ' + response.getBody(),
                    'Callout'
                );
                return;
            }

            List<HolidayApiWrapper.HolidayItem> apiHolidays =
                HolidayApiWrapper.parse(response.getBody());

            List<Holiday__c> holidaysToUpsert =
                new List<Holiday__c>();

            for (HolidayApiWrapper.HolidayItem item : apiHolidays) {

                // API request already filters national holidays.
                // This check adds another safeguard.
                Boolean isNational = false;

                for (String holidayType : item.types) {
                    if (
                        holidayType != null &&
                        holidayType.toLowerCase().contains('national')
                    ) {
                        isNational = true;
                        break;
                    }
                }

                if (!isNational) {
                    continue;
                }

                if (
                    String.isBlank(item.name) ||
                    String.isBlank(item.holidayDate)
                ) {
                    continue;
                }

                Date holidayDate = Date.valueOf(item.holidayDate);

                String normalizedName = item.name
                    .toLowerCase()
                    .replaceAll('[^a-z0-9]', '');

                String externalKey =
                    'IN-' + item.holidayDate + '-' + normalizedName;

                holidaysToUpsert.add(
                    new Holiday__c(
                        Name = item.name.length() > 80
                            ? item.name.substring(0, 80)
                            : item.name,
                        Holiday_Date__c = holidayDate,
                        Country_Code__c = 'IN',
                        External_ID__c = externalKey
                    )
                );
            }

            if (holidaysToUpsert.isEmpty()) {
                return;
            }

            Database.UpsertResult[] results = Database.upsert(
                holidaysToUpsert,
                Holiday__c.Fields.External_ID__c,
                false
            );

            Integer failedRecords = 0;

            for (Database.UpsertResult result : results) {

                if (!result.isSuccess()) {
                    failedRecords++;

                    for (Database.Error error : result.getErrors()) {
                        logError(
                            'Holiday upsert failed: ' +
                            error.getMessage(),
                            'Integration'
                        );
                    }
                }
            }

            if (failedRecords > 0) {
                logError(
                    'Holiday sync completed with ' +
                    failedRecords + ' failed records.',
                    'Integration'
                );
            }

        } catch (Exception ex) {

            logError(
                ex.getMessage() + '\n' + ex.getStackTraceString(),
                'Apex'
            );
        }
    }

    private static void logError(
        String message,
        String errorType
    ) {
        try {
            Error_Log__c errorRecord = new Error_Log__c(
                Error_Message__c = message,
                Error_Type__c = errorType,
                Source__c = 'HolidaySyncQueueable',
                Error_Date__c = System.now(),
                Status__c = 'New'
            );

            insert errorRecord;

        } catch (Exception loggingException) {
            System.debug(
                LoggingLevel.ERROR,
                'Unable to save Holiday API error log.'
            );
        }
    }
}
