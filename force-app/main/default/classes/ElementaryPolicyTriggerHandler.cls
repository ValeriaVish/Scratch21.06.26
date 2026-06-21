/**
 * Trigger handler for Elementary_Policy__c.
 * Acts as a thin dispatcher to a list of IElementaryPolicyEventHelper helpers,
 * each handling one independent concern. Add new concerns by appending to the
 * helpers list — the handler body never has to change.
 *
 * Mirrors the MortgageConsultTriggerHandler precedent in this project.
 */
public with sharing class ElementaryPolicyTriggerHandler extends TriggerHandler {
    @TestVisible
    private static Boolean byPassTrigger = false;

    @TestVisible
    private static List<IElementaryPolicyEventHelper> helpers = new List<IElementaryPolicyEventHelper>{
        new ElementaryPolicyCarrierTotalsHelper()
    };

    public override void afterInsert(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        if (byPassTrigger)
            return;
        List<Elementary_Policy__c> typed = (List<Elementary_Policy__c>) newRecordList;
        for (IElementaryPolicyEventHelper helper : helpers) {
            helper.handleAfterInsert(typed);
        }
    }

    public override void afterUpdate(
        Map<Id, SObject> newRecordMap,
        Map<Id, SObject> oldRecordMap
    ) {
        if (byPassTrigger)
            return;
        Map<Id, Elementary_Policy__c> typedNew = (Map<Id, Elementary_Policy__c>) newRecordMap;
        Map<Id, Elementary_Policy__c> typedOld = (Map<Id, Elementary_Policy__c>) oldRecordMap;
        for (IElementaryPolicyEventHelper helper : helpers) {
            helper.handleAfterUpdate(typedNew, typedOld);
        }
    }

    public override void afterDelete(Map<Id, SObject> oldRecordMap) {
        if (byPassTrigger)
            return;
        Map<Id, Elementary_Policy__c> typed = (Map<Id, Elementary_Policy__c>) oldRecordMap;
        for (IElementaryPolicyEventHelper helper : helpers) {
            helper.handleAfterDelete(typed);
        }
    }

    public override void afterUndelete(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        if (byPassTrigger)
            return;
        List<Elementary_Policy__c> typed = (List<Elementary_Policy__c>) newRecordList;
        for (IElementaryPolicyEventHelper helper : helpers) {
            helper.handleAfterUndelete(typed);
        }
    }
}