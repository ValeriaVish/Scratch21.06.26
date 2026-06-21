/**
 * Bulk-safe recompute of Account.Total_Policies__c on Insurance Company Accounts.
 * Replaces Elementary_Policy_Sum_Total_Policies_in_Insurance_Company &
 * Life_Policy_Sum_Total_Policies_in_Insurance_Company flows (PFS-399).
 *
 * Two aggregate SOQLs + one partial-save DML, regardless of how many policies / carriers.
 * Elementary uses Insurance_Company__c; Life uses Carrier__c (the always-populated field;
 * fixes the historic undercount where Life policies set only Carrier__c).
 */
public with sharing class PolicyTotalRecomputeService {
    public static void recomputeForCarriers(Set<Id> carrierIds) {
        if (carrierIds == null || carrierIds.isEmpty()) {
            return;
        }
        carrierIds.remove(null);
        if (carrierIds.isEmpty()) {
            return;
        }

        Map<Id, Integer> elemCounts = countElementaryByCarrier(carrierIds);
        Map<Id, Integer> lifeCounts = countLifeByCarrier(carrierIds);

        List<Account> updates = new List<Account>();
        for (Id carrierId : carrierIds) {
            Integer total =
                (elemCounts.containsKey(carrierId)
                    ? elemCounts.get(carrierId)
                    : 0) +
                (lifeCounts.containsKey(carrierId)
                    ? lifeCounts.get(carrierId)
                    : 0);
            updates.add(new Account(Id = carrierId, Total_Policies__c = total));
        }

        Database.SaveResult[] results = Database.update(updates, false);
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                System.debug(
                    LoggingLevel.ERROR,
                    'PFS-399 PolicyTotalRecomputeService failed to update Account ' +
                        updates[i].Id +
                        ': ' +
                        results[i].getErrors()
                );
            }
        }
    }

    private static Map<Id, Integer> countElementaryByCarrier(
        Set<Id> carrierIds
    ) {
        Map<Id, Integer> counts = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT Insurance_Company__c carrier, COUNT(Id) cnt
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c IN :carrierIds
            GROUP BY Insurance_Company__c
        ]) {
            counts.put((Id) ar.get('carrier'), (Integer) ar.get('cnt'));
        }
        return counts;
    }

    private static Map<Id, Integer> countLifeByCarrier(Set<Id> carrierIds) {
        Map<Id, Integer> counts = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT Carrier__c carrier, COUNT(Id) cnt
            FROM Life_Policy__c
            WHERE Carrier__c IN :carrierIds
            GROUP BY Carrier__c
        ]) {
            counts.put((Id) ar.get('carrier'), (Integer) ar.get('cnt'));
        }
        return counts;
    }
}