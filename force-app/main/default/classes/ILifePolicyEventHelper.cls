/**
 * Contract for after-save event helpers attached to Life_Policy__c.
 * Each concern that needs to react to Life_Policy__c DML lives in its own
 * helper class implementing this interface. LifePolicyTriggerHandler dispatches
 * to a list of these helpers in order.
 *
 * Mirrors the IMortgageConsultEventHelper precedent in this project.
 */
public interface ILifePolicyEventHelper {
    void handleAfterInsert(List<Life_Policy__c> newRecordList);
    void handleAfterUpdate(
        Map<Id, Life_Policy__c> newRecordMap,
        Map<Id, Life_Policy__c> oldRecordMap
    );
    void handleAfterDelete(Map<Id, Life_Policy__c> oldRecordMap);
    void handleAfterUndelete(List<Life_Policy__c> newRecordList);
}