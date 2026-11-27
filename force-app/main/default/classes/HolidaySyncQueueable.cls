
public with sharing class HolidaySyncQueueable
    implements Queueable, Database.AllowsCallouts {

    private Integer yearToSync;

    // Constructor: receives the year to synchronize
    public HolidaySyncQueueable(Integer yearToSync) {
        this.yearToSync = yearToSync;
    }

    // Salesforce executes this method in the background
    public void execute(QueueableContext context) {

        try {

            // 1. Configure HTTP request
            HttpRequest request = new HttpRequest();

            request.setEndpoint(
                'callout:Nager_Date_API/api/v3/PublicHolidays/' +
                yearToSync + '/IN'
            );

            request.setMethod('GET');
            request.setHeader('Accept', 'application/json');
            request.setTimeout(120000);

            // 2. Send request
            Http http = new Http();
            HttpResponse response = http.send(request);

            // 3. Check HTTP response
            if (response.getStatusCode() != 200) {
                logError(
                    'Callout',
                    'Nager API returned HTTP ' +
                    response.getStatusCode() + ': ' +
                    response.getBody(),
                    null
                );
                return;
            }

            // 4. Parse JSON response
            List<Object> responseData =
                (List<Object>) JSON.deserializeUntyped(
                    response.getBody()
                );

            List<HolidayApiWrapper> holidays =
                new List<HolidayApiWrapper>();

            for (Object item : responseData) {

                Map<String, Object> holidayData =
                    (Map<String, Object>) item;

                HolidayApiWrapper holiday =
                    new HolidayApiWrapper();

                holiday.holidayDate =
                    (String) holidayData.get('date');

                holiday.name =
                    (String) holidayData.get('name');

                holiday.countryCode =
                    (String) holidayData.get('countryCode');

                holidays.add(holiday);
            }

            // 5. Convert wrapper objects into Salesforce records
            List<Holiday__c> holidayRecords =
                new List<Holiday__c>();

            for (HolidayApiWrapper holiday : holidays) {

                if (String.isBlank(holiday.holidayDate) ||
                    String.isBlank(holiday.name) ||
                    String.isBlank(holiday.countryCode)) {
                    continue;
                }

                Date holidayDate = Date.valueOf(
                    holiday.holidayDate
                );

                Holiday__c holidayRecord = new Holiday__c();

                holidayRecord.Name = holiday.name;
                holidayRecord.Holiday_Date__c = holidayDate;
                holidayRecord.Country_Code__c =
                    holiday.countryCode;

                holidayRecord.External_ID__c =
                    holiday.countryCode + '-' +
                    String.valueOf(holidayDate);

                holidayRecords.add(holidayRecord);
            }

            // 6. Upsert using External ID
            if (!holidayRecords.isEmpty()) {

                Database.UpsertResult[] results =
                    Database.upsert(
                        holidayRecords,
                        Holiday__c.Fields.External_ID__c,
                        false
                    );

                List<Error_Log__c> errorLogs =
                    new List<Error_Log__c>();

                for (Integer i = 0; i < results.size(); i++) {

                    if (!results[i].isSuccess()) {

                        for (Database.Error err :
                            results[i].getErrors()) {

                            errorLogs.add(
                                buildErrorLog(
                                    'Integration',
                                    err.getMessage(),
                                    holidayRecords[i].Id
                                )
                            );
                        }
                    }
                }

                if (!errorLogs.isEmpty()) {
                    insert errorLogs;
                }
            }

        } catch (Exception e) {

            // 7. Log unexpected integration errors
            logError(
                'Integration',
                e.getMessage(),
                null
            );
        }
    }

    private static Error_Log__c buildErrorLog(
        String errorType,
        String message,
        Id relatedRecordId
    ) {
        Error_Log__c errorLog = new Error_Log__c();

        errorLog.Error_Type__c = errorType;
        errorLog.Error_Message__c = message;
        errorLog.Source__c = 'HolidaySyncQueueable';
        errorLog.Error_Date__c = System.now();
        errorLog.Status__c = 'New';

        if (relatedRecordId != null) {
            errorLog.Related_Record_ID__c =
                String.valueOf(relatedRecordId);
        }

        return errorLog;
    }

    private static void logError(
        String errorType,
        String message,
        Id relatedRecordId
    ) {
        try {
            insert buildErrorLog(
                errorType,
                message,
                relatedRecordId
            );
        } catch (Exception loggingException) {
            System.debug(
                LoggingLevel.ERROR,
                'Unable to save integration error: ' +
                loggingException.getMessage()
            );
        }
    }
}
