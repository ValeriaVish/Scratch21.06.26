/**
 * Trigger handler for Life_Policy__c.
 * Acts as a thin dispatcher to a list of ILifePolicyEventHelper helpers,
 * each handling one independent concern. Add new concerns by appending to the
 * helpers list — the handler body never has to change.
 *
 * Mirrors the MortgageConsultTriggerHandler precedent in this project.
 */
public with sharing class LifePolicyTriggerHandler extends TriggerHandler {
    @TestVisible
    private static Boolean byPassTrigger = false;

    @TestVisible
    private static List<ILifePolicyEventHelper> helpers = new List<ILifePolicyEventHelper>{
        new LifePolicyCarrierTotalsHelper()
    };

    public override void afterInsert(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        if (byPassTrigger)
            return;
        List<Life_Policy__c> typed = (List<Life_Policy__c>) newRecordList;
        for (ILifePolicyEventHelper helper : helpers) {
            helper.handleAfterInsert(typed);
        }
    }

    public override void afterUpdate(
        Map<Id, SObject> newRecordMap,
        Map<Id, SObject> oldRecordMap
    ) {
        if (byPassTrigger)
            return;
        Map<Id, Life_Policy__c> typedNew = (Map<Id, Life_Policy__c>) newRecordMap;
        Map<Id, Life_Policy__c> typedOld = (Map<Id, Life_Policy__c>) oldRecordMap;
        for (ILifePolicyEventHelper helper : helpers) {
            helper.handleAfterUpdate(typedNew, typedOld);
        }
    }

    public override void afterDelete(Map<Id, SObject> oldRecordMap) {
        if (byPassTrigger)
            return;
        Map<Id, Life_Policy__c> typed = (Map<Id, Life_Policy__c>) oldRecordMap;
        for (ILifePolicyEventHelper helper : helpers) {
            helper.handleAfterDelete(typed);
        }
    }

    public override void afterUndelete(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        if (byPassTrigger)
            return;
        List<Life_Policy__c> typed = (List<Life_Policy__c>) newRecordList;
        for (ILifePolicyEventHelper helper : helpers) {
            helper.handleAfterUndelete(typed);
        }
    }
}