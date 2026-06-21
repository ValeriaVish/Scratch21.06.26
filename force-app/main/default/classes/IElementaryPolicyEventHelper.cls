/**
 * Contract for after-save event helpers attached to Elementary_Policy__c.
 * Each concern that needs to react to Elementary_Policy__c DML lives in its own
 * helper class implementing this interface. ElementaryPolicyTriggerHandler
 * dispatches to a list of these helpers in order.
 *
 * Mirrors the IMortgageConsultEventHelper precedent in this project.
 */
public interface IElementaryPolicyEventHelper {
    void handleAfterInsert(List<Elementary_Policy__c> newRecordList);
    void handleAfterUpdate(
        Map<Id, Elementary_Policy__c> newRecordMap,
        Map<Id, Elementary_Policy__c> oldRecordMap
    );
    void handleAfterDelete(Map<Id, Elementary_Policy__c> oldRecordMap);
    void handleAfterUndelete(List<Elementary_Policy__c> newRecordList);
}