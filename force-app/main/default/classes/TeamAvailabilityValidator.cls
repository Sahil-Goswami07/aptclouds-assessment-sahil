
public with sharing class TeamAvailabilityValidator {

    private static final Set<String> ACTIVE_STATUSES =
        new Set<String>{'Pending Approval', 'Approved'};

    public static void validateRequests(
        List<Leave_Request__c> requests
    ) {
        Leave_Configuration__mdt config =
            Leave_Configuration__mdt.getInstance('Default_Configuration');

        if (config == null ||
            config.Team_Availability_Threshold__c == null) {
            for (Leave_Request__c req : requests) {
                req.addError('Team availability configuration is missing.');
            }
            return;
        }

        Decimal threshold = config.Team_Availability_Threshold__c;

        Set<Id> employeeIds = new Set<Id>();
        Date firstDate;
        Date lastDate;

        for (Leave_Request__c req : requests) {
            if (req.Employee__c == null ||
                req.Start_Date__c == null ||
                req.End_Date__c == null ||
                !isActive(req.Status__c)) {
                continue;
            }

            employeeIds.add(req.Employee__c);

            if (firstDate == null || req.Start_Date__c < firstDate) {
                firstDate = req.Start_Date__c;
            }
            if (lastDate == null || req.End_Date__c > lastDate) {
                lastDate = req.End_Date__c;
            }
        }

        if (employeeIds.isEmpty()) return;

        // Find each employee's manager
        Map<Id, Id> managerByEmployee = new Map<Id, Id>();
        Set<Id> managerIds = new Set<Id>();

        for (Employee__c emp : [
            SELECT Id, Manager__c
            FROM Employee__c
            WHERE Id IN :employeeIds
            WITH SYSTEM_MODE
        ]) {
            if (emp.Manager__c != null) {
                managerByEmployee.put(emp.Id, emp.Manager__c);
                managerIds.add(emp.Manager__c);
            }
        }

        // Find active team members under those managers
        Map<Id, Set<Id>> teamByManager = new Map<Id, Set<Id>>();
        Map<Id, Id> managerByTeamEmployee = new Map<Id, Id>();

        for (Employee__c emp : [
            SELECT Id, Manager__c
            FROM Employee__c
            WHERE Manager__c IN :managerIds
            AND Active__c = true
            WITH SYSTEM_MODE
        ]) {
            if (!teamByManager.containsKey(emp.Manager__c)) {
                teamByManager.put(emp.Manager__c, new Set<Id>());
            }

            teamByManager.get(emp.Manager__c).add(emp.Id);
            managerByTeamEmployee.put(emp.Id, emp.Manager__c);
        }

        // Prepare a calendar of employees on leave for each manager
        Map<Id, Map<Date, Set<Id>>> leaveCalendar =
            new Map<Id, Map<Date, Set<Id>>>();

        Set<Id> teamEmployeeIds = new Set<Id>();
        for (Set<Id> team : teamByManager.values()) {
            teamEmployeeIds.addAll(team);
        }

        Set<Id> currentRequestIds = new Set<Id>();
        for (Leave_Request__c req : requests) {
            if (req.Id != null) currentRequestIds.add(req.Id);
        }

        // Add existing pending and approved leaves
        if (!teamEmployeeIds.isEmpty()) {
            for (Leave_Request__c oldReq : [
                SELECT Id, Employee__c, Start_Date__c, End_Date__c
                FROM Leave_Request__c
                WHERE Employee__c IN :teamEmployeeIds
                AND Status__c IN :ACTIVE_STATUSES
                AND Start_Date__c <= :lastDate
                AND End_Date__c >= :firstDate
                AND Id NOT IN :currentRequestIds
                WITH SYSTEM_MODE
            ]) {
                addToCalendar(
                    leaveCalendar,
                    managerByTeamEmployee.get(oldReq.Employee__c),
                    oldReq.Employee__c,
                    oldReq.Start_Date__c,
                    oldReq.End_Date__c
                );
            }
        }

        // Add incoming requests, including bulk records
        for (Leave_Request__c req : requests) {
            if (!isActive(req.Status__c) ||
                req.Start_Date__c == null ||
                req.End_Date__c == null) {
                continue;
            }

            Id managerId = managerByEmployee.get(req.Employee__c);

            if (managerId == null ||
                !teamByManager.containsKey(managerId)) {
                req.addError('Employee must have a manager and active team.');
                continue;
            }

            addToCalendar(
                leaveCalendar,
                managerId,
                req.Employee__c,
                req.Start_Date__c,
                req.End_Date__c
            );
        }

        // Check every day of each incoming request
        for (Leave_Request__c req : requests) {
            if (!isActive(req.Status__c) ||
                req.Start_Date__c == null ||
                req.End_Date__c == null) {
                continue;
            }

            Id managerId = managerByEmployee.get(req.Employee__c);
            if (managerId == null ||
                !teamByManager.containsKey(managerId)) {
                continue;
            }

            Integer teamSize = teamByManager.get(managerId).size();

            if (teamSize == 0) {
                req.addError('Manager team has no active employees.');
                continue;
            }

            for (Date day = req.Start_Date__c;
                 day <= req.End_Date__c;
                 day = day.addDays(1)) {

                Set<Id> onLeave = new Set<Id>();

                if (leaveCalendar.containsKey(managerId) &&
                    leaveCalendar.get(managerId).containsKey(day)) {
                    onLeave = leaveCalendar.get(managerId).get(day);
                }

                Integer available = teamSize - onLeave.size();

                Decimal availablePercent =
                    (Decimal.valueOf(String.valueOf(available)) * 100) /
                    Decimal.valueOf(String.valueOf(teamSize));

                if (availablePercent < threshold) {
                    req.addError(
                        'Leave rejected: team availability would fall below ' +
                        threshold + '% on ' + day.format() + '.'
                    );
                    break;
                }
            }
        }
    }

    private static Boolean isActive(String status) {
        return status == null || ACTIVE_STATUSES.contains(status);
    }

    private static void addToCalendar(
        Map<Id, Map<Date, Set<Id>>> calendar,
        Id managerId,
        Id employeeId,
        Date startDate,
        Date endDate
    ) {
        if (managerId == null || employeeId == null ||
            startDate == null || endDate == null) {
            return;
        }

        if (!calendar.containsKey(managerId)) {
            calendar.put(managerId, new Map<Date, Set<Id>>());
        }

        for (Date day = startDate; day <= endDate; day = day.addDays(1)) {
            if (!calendar.get(managerId).containsKey(day)) {
                calendar.get(managerId).put(day, new Set<Id>());
            }

            calendar.get(managerId).get(day).add(employeeId);
        }
    }
}
