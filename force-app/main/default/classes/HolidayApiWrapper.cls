
public class HolidayApiWrapper {

    public class HolidayItem {
        public String name;
        public String holidayDate;
        public List<String> types;
    }

    public static List<HolidayItem> parse(String jsonBody) {

        Map<String, Object> root =
            (Map<String, Object>) JSON.deserializeUntyped(jsonBody);

        Map<String, Object> response =
            (Map<String, Object>) root.get('response');

        if (response == null) {
            throw new HolidayApiException(
                'Calendarific response is missing response object.'
            );
        }

        List<Object> rawHolidays =
            (List<Object>) response.get('holidays');

        List<HolidayItem> results = new List<HolidayItem>();

        if (rawHolidays == null) {
            return results;
        }

        for (Object rawHoliday : rawHolidays) {

            Map<String, Object> holiday =
                (Map<String, Object>) rawHoliday;

            HolidayItem item = new HolidayItem();
            item.name = (String) holiday.get('name');

            Map<String, Object> dateInfo =
                (Map<String, Object>) holiday.get('date');

            if (dateInfo != null) {
                item.holidayDate = (String) dateInfo.get('iso');
            }

            item.types = new List<String>();

            List<Object> rawTypes =
                (List<Object>) holiday.get('type');

            if (rawTypes != null) {
                for (Object rawType : rawTypes) {
                    item.types.add((String) rawType);
                }
            }

            results.add(item);
        }

        return results;
    }

    public class HolidayApiException extends Exception {}
}
