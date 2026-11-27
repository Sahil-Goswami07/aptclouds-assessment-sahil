
public with sharing class LeaveBalanceValidator {

    public static void validateBalance(
        List<Leave_Request__c> newRecords,
        Map<Id, Leave_Request__c> oldMap
    ) {
        Map<Id, Decimal> netAdditionalDays =
            new Map<Id, Decimal>();

        Set<Id> balanceIds = new Set<Id>();

        // Calculate net change in pending days per balance.
        for (Leave_Request__c request : newRecords) {

            // Remove old pending reservation from its previous balance.
            if (oldMap != null && oldMap.containsKey(request.Id)) {

                Leave_Request__c oldRequest =
                    oldMap.get(request.Id);

                if (oldRequest.Status__c == 'Pending Approval' &&
                    oldRequest.Leave_Balance__c != null) {

                    Decimal oldDays = oldRequest.Working_Days__c == null
                        ? 0 : oldRequest.Working_Days__c;

                    Id oldBalanceId = oldRequest.Leave_Balance__c;

                    Decimal current = netAdditionalDays.containsKey(oldBalanceId)
                        ? netAdditionalDays.get(oldBalanceId) : 0;

                    netAdditionalDays.put(
                        oldBalanceId,
                        current - oldDays
                    );

                    balanceIds.add(oldBalanceId);
                }
            }

            // Add new pending reservation to its selected balance.
            if (request.Status__c == 'Pending Approval' &&
                request.Leave_Balance__c != null) {

                Decimal newDays = request.Working_Days__c == null
                    ? 0 : request.Working_Days__c;

                Id newBalanceId = request.Leave_Balance__c;

                Decimal current = netAdditionalDays.containsKey(newBalanceId)
                    ? netAdditionalDays.get(newBalanceId) : 0;

                netAdditionalDays.put(
                    newBalanceId,
                    current + newDays
                );

                balanceIds.add(newBalanceId);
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

        for (Id balanceId : netAdditionalDays.keySet()) {

            Decimal additionalDays =
                netAdditionalDays.get(balanceId);

            // Reductions in pending days do not need balance validation.
            if (additionalDays <= 0) {
                continue;
            }

            Leave_Balance__c balance = balances.get(balanceId);

            if (balance == null) {
                for (Leave_Request__c request : newRecords) {
                    if (request.Leave_Balance__c == balanceId) {
                        request.addError(
                            'The selected leave balance could not be found.'
                        );
                    }
                }
                continue;
            }

            Decimal available = balance.Available_Days__c == null
                ? 0 : balance.Available_Days__c;

            if (additionalDays > available) {
                for (Leave_Request__c request : newRecords) {
                    if (request.Leave_Balance__c == balanceId &&
                        request.Status__c == 'Pending Approval') {

                        request.addError(
                            'Insufficient leave balance. Available days: ' +
                            available +
                            '. Additional pending days requested: ' +
                            additionalDays
                        );
                    }
                }
            }
        }
    }
}
