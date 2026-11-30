
public without sharing class LeaveBalanceService {

    public static void syncBalances(
        List<Leave_Request__c> newRecords,
        Map<Id, Leave_Request__c> oldMap
    ) {
        Map<Id, Decimal> pendingDeltas = new Map<Id, Decimal>();
        Map<Id, Decimal> usedDeltas = new Map<Id, Decimal>();

        Set<Id> balanceIds = new Set<Id>();

        // Track which requests contributed to each balance
        Map<Id, Set<Id>> requestsByBalance =
            new Map<Id, Set<Id>>();

        // Remove old contributions during updates
        if (oldMap != null) {
            for (Leave_Request__c oldRequest : oldMap.values()) {

                addContribution(
                    oldRequest,
                    -1,
                    pendingDeltas,
                    usedDeltas,
                    balanceIds
                );

                trackRequest(
                    oldRequest,
                    requestsByBalance
                );
            }
        }

        // Add new contributions
        for (Leave_Request__c newRequest : newRecords) {

            addContribution(
                newRequest,
                1,
                pendingDeltas,
                usedDeltas,
                balanceIds
            );

            trackRequest(
                newRequest,
                requestsByBalance
            );
        }

        if (balanceIds.isEmpty()) {
            return;
        }

        // Lock balances to prevent concurrent update conflicts
        List<Leave_Balance__c> balances = [
            SELECT Id, Pending_Days__c, Used_Days__c
            FROM Leave_Balance__c
            WHERE Id IN :balanceIds
            FOR UPDATE
        ];

        Map<Id, Leave_Balance__c> balanceMap =
            new Map<Id, Leave_Balance__c>(balances);

        Set<Id> invalidBalanceIds = new Set<Id>();

        // Detect missing balances
        for (Id balanceId : balanceIds) {
            if (!balanceMap.containsKey(balanceId)) {
                invalidBalanceIds.add(balanceId);
            }
        }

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
                invalidBalanceIds.add(balance.Id);
                continue;
            }

            balance.Pending_Days__c = pending;
            balance.Used_Days__c = used;

            balancesToUpdate.add(balance);
        }

        // Add errors to the affected requests
        if (!invalidBalanceIds.isEmpty()) {

            for (Leave_Request__c request : newRecords) {

                Boolean affected = false;

                for (Id balanceId : invalidBalanceIds) {

                    if (requestsByBalance.containsKey(balanceId) &&
                        requestsByBalance.get(balanceId).contains(request.Id)) {
                        affected = true;
                        break;
                    }
                }

                if (affected) {
                    request.addError(
                        'Leave balance could not be updated because ' +
                        'the resulting pending or used balance would be negative.'
                    );
                }
            }

            return;
        }

        // Backend balance update in system mode
        if (!balancesToUpdate.isEmpty()) {

            Database.update(
                balancesToUpdate,
                true,
                AccessLevel.SYSTEM_MODE
            );
        }
    }

    private static void trackRequest(
        Leave_Request__c request,
        Map<Id, Set<Id>> requestsByBalance
    ) {
        if (request.Leave_Balance__c == null ||
            request.Id == null) {
            return;
        }

        Id balanceId = request.Leave_Balance__c;

        if (!requestsByBalance.containsKey(balanceId)) {
            requestsByBalance.put(
                balanceId,
                new Set<Id>()
            );
        }

        requestsByBalance.get(balanceId).add(request.Id);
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
