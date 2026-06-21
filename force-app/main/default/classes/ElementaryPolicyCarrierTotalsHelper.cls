/**
 * Maintains Account.ProFin__Total_Policies__c on the carrier (Insurance Company)
 * when Elementary_Policy__c records are inserted, updated, deleted, or undeleted.
 * Replaces the Elementary_Policy_Sum_Total_Policies_in_Insurance_Company flow (PFS-399).
 *
 * Filters by Insurance_Company__c — the carrier field that the Apex insertion
 * pipelines populate for Elementary_Policy__c (HarHabitohInsertionController.cls:602).
 */
public with sharing class ElementaryPolicyCarrierTotalsHelper implements IElementaryPolicyEventHelper {
    public void handleAfterInsert(List<Elementary_Policy__c> newRecordList) {
        Set<Id> carrierIds = new Set<Id>();
        for (Elementary_Policy__c p : newRecordList) {
            if (p.Insurance_Company__c != null) {
                carrierIds.add(p.Insurance_Company__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }

    public void handleAfterUpdate(
        Map<Id, Elementary_Policy__c> newRecordMap,
        Map<Id, Elementary_Policy__c> oldRecordMap
    ) {
        Set<Id> carrierIds = new Set<Id>();
        for (Id recId : newRecordMap.keySet()) {
            Elementary_Policy__c newRec = newRecordMap.get(recId);
            Elementary_Policy__c oldRec = oldRecordMap.get(recId);
            if (newRec.Insurance_Company__c != oldRec.Insurance_Company__c) {
                if (newRec.Insurance_Company__c != null)
                    carrierIds.add(newRec.Insurance_Company__c);
                if (oldRec.Insurance_Company__c != null)
                    carrierIds.add(oldRec.Insurance_Company__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }

    public void handleAfterDelete(Map<Id, Elementary_Policy__c> oldRecordMap) {
        Set<Id> carrierIds = new Set<Id>();
        for (Elementary_Policy__c p : oldRecordMap.values()) {
            if (p.Insurance_Company__c != null) {
                carrierIds.add(p.Insurance_Company__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }

    public void handleAfterUndelete(List<Elementary_Policy__c> newRecordList) {
        Set<Id> carrierIds = new Set<Id>();
        for (Elementary_Policy__c p : newRecordList) {
            if (p.Insurance_Company__c != null) {
                carrierIds.add(p.Insurance_Company__c);
            }
        }
        PolicyTotalRecomputeService.recomputeForCarriers(carrierIds);
    }
}