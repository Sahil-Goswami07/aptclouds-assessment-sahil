
public with sharing class LeaveBalanceValidator {

    public static void validateBalance(
        List<Leave_Request__c> newRecords,
        Map<Id, Leave_Request__c> oldMap
    ) {
        Map<Id, Decimal> additionalDays = new Map<Id, Decimal>();
        Set<Id> balanceIds = new Set<Id>();

        for (Leave_Request__c request : newRecords) {

            if (request.Leave_Balance__c == null ||
                request.Working_Days__c == null) {
                continue;
            }

            Decimal oldPendingDays = 0;

            if (oldMap != null && oldMap.containsKey(request.Id)) {
                Leave_Request__c oldRequest = oldMap.get(request.Id);

                if (oldRequest.Status__c == 'Pending Approval' &&
                    oldRequest.Leave_Balance__c == request.Leave_Balance__c) {
                    oldPendingDays = oldRequest.Working_Days__c == null
                        ? 0 : oldRequest.Working_Days__c;
                }
            }

            Decimal newPendingDays =
                request.Status__c == 'Pending Approval'
                ? request.Working_Days__c : 0;

            Decimal delta = newPendingDays - oldPendingDays;

            if (delta > 0) {
                Id balanceId = request.Leave_Balance__c;

                Decimal current = additionalDays.containsKey(balanceId)
                    ? additionalDays.get(balanceId) : 0;

                additionalDays.put(balanceId, current + delta);
                balanceIds.add(balanceId);
            }
        }

        if (balanceIds.isEmpty()) {
            return;
        }

        Map<Id, Leave_Balance__c> balances =
            new Map<Id, Leave_Balance__c>([
                SELECT Id, Available_Days__c
                FROM Leave_Balance__c
                WHERE Id IN :balanceIds
                FOR UPDATE
            ]);

        for (Id balanceId : additionalDays.keySet()) {

            Leave_Balance__c balance = balances.get(balanceId);

            if (balance == null) {
                newRecords[0].addError(
                    'The selected leave balance could not be found.'
                );
                return;
            }

            Decimal available = balance.Available_Days__c == null
                ? 0 : balance.Available_Days__c;

            if (additionalDays.get(balanceId) > available) {
                for (Leave_Request__c request : newRecords) {
                    if (request.Leave_Balance__c == balanceId &&
                        request.Status__c == 'Pending Approval') {
                        request.addError(
                            'Insufficient leave balance. Available days: ' +
                            available
                        );
                    }
                }
            }
        }
    }
}
