/**
 * Maintains Account.ProFin__Total_Policies__c on the carrier (Insurance Company)
 * when Life_Policy__c records are inserted, updated, deleted, or undeleted.
 * Replaces the Life_Policy_Sum_Total_Policies_in_Insurance_Company flow (PFS-399).
 *
 * Filters by Carrier__c — the carrier field that the Apex insertion pipelines
 * always populate for Life_Policy__c (HarHabitohInsertionController.cls:505 and
 * MislakaBuilder line 874). Insurance_Company__c is not always populated — the
 * old flow filtered by it and undercounted ~10,894 BMC Life policies.
 */
public with sharing class LifePolicyCarrierTotalsHelper implements ILifePolicyEventHelper {
    public void handleAfterInsert(List<Life_Policy__c> newRecordList) {
        Set<Id> carrierIds = new Set<Id>();
        for (Life_Policy__c p : newRecordList) {
            if (p.Carrier__c != null) {
                carrierIds.add(p.Carrier__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }

    public void handleAfterUpdate(
        Map<Id, Life_Policy__c> newRecordMap,
        Map<Id, Life_Policy__c> oldRecordMap
    ) {
        Set<Id> carrierIds = new Set<Id>();
        for (Id recId : newRecordMap.keySet()) {
            Life_Policy__c newRec = newRecordMap.get(recId);
            Life_Policy__c oldRec = oldRecordMap.get(recId);
            if (newRec.Carrier__c != oldRec.Carrier__c) {
                if (newRec.Carrier__c != null)
                    carrierIds.add(newRec.Carrier__c);
                if (oldRec.Carrier__c != null)
                    carrierIds.add(oldRec.Carrier__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }

    public void handleAfterDelete(Map<Id, Life_Policy__c> oldRecordMap) {
        Set<Id> carrierIds = new Set<Id>();
        for (Life_Policy__c p : oldRecordMap.values()) {
            if (p.Carrier__c != null) {
                carrierIds.add(p.Carrier__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }

    public void handleAfterUndelete(List<Life_Policy__c> newRecordList) {
        Set<Id> carrierIds = new Set<Id>();
        for (Life_Policy__c p : newRecordList) {
            if (p.Carrier__c != null) {
                carrierIds.add(p.Carrier__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }
}