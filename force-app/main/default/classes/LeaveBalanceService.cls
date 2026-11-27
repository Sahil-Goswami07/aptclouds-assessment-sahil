
public with sharing class LeaveBalanceService {

    public static void syncBalances(
        List<Leave_Request__c> newRecords,
        Map<Id, Leave_Request__c> oldMap
    ) {
        Map<Id, Decimal> pendingDeltas = new Map<Id, Decimal>();
        Map<Id, Decimal> usedDeltas = new Map<Id, Decimal>();

        Set<Id> balanceIds = new Set<Id>();

        // Remove the old contribution during updates
        if (oldMap != null) {
            for (Leave_Request__c oldRequest : oldMap.values()) {
                addContribution(
                    oldRequest,
                    -1,
                    pendingDeltas,
                    usedDeltas,
                    balanceIds
                );
            }
        }

        // Add the new contribution
        for (Leave_Request__c newRequest : newRecords) {
            addContribution(
                newRequest,
                1,
                pendingDeltas,
                usedDeltas,
                balanceIds
            );
        }

        if (balanceIds.isEmpty()) {
            return;
        }

        // Lock balances to reduce concurrent update conflicts
        List<Leave_Balance__c> balances = [
            SELECT Id, Pending_Days__c, Used_Days__c
            FROM Leave_Balance__c
            WHERE Id IN :balanceIds
            FOR UPDATE
        ];

        List<Leave_Balance__c> balancesToUpdate =
            new List<Leave_Balance__c>();

        for (Leave_Balance__c balance : balances) {

            Decimal pending =
                balance.Pending_Days__c == null
                ? 0 : balance.Pending_Days__c;

            Decimal used =
                balance.Used_Days__c == null
                ? 0 : balance.Used_Days__c;

            pending += pendingDeltas.containsKey(balance.Id)
                ? pendingDeltas.get(balance.Id) : 0;

            used += usedDeltas.containsKey(balance.Id)
                ? usedDeltas.get(balance.Id) : 0;

            if (pending < 0 || used < 0) {
                newRecords[0].addError(
                    'Leave balance cannot become negative. Please verify the request status and balance.'
                );
                return;
            }

            balance.Pending_Days__c = pending;
            balance.Used_Days__c = used;

            balancesToUpdate.add(balance);
        }

        if (!balancesToUpdate.isEmpty()) {
            update balancesToUpdate;
        }
    }

    private static void addContribution(
        Leave_Request__c request,
        Decimal multiplier,
        Map<Id, Decimal> pendingDeltas,
        Map<Id, Decimal> usedDeltas,
        Set<Id> balanceIds
    ) {
        if (request.Leave_Balance__c == null ||
            request.Working_Days__c == null) {
            return;
        }

        Id balanceId = request.Leave_Balance__c;
        Decimal days = request.Working_Days__c * multiplier;

        balanceIds.add(balanceId);

        if (request.Status__c == 'Pending Approval') {

            Decimal currentPending =
                pendingDeltas.containsKey(balanceId)
                ? pendingDeltas.get(balanceId) : 0;

            pendingDeltas.put(
                balanceId,
                currentPending + days
            );

        } else if (request.Status__c == 'Approved') {

            Decimal currentUsed =
                usedDeltas.containsKey(balanceId)
                ? usedDeltas.get(balanceId) : 0;

            usedDeltas.put(
                balanceId,
                currentUsed + days
            );
        }
    }
}
