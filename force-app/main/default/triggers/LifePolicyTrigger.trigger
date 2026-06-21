trigger LifePolicyTrigger on Life_Policy__c(
    after insert,
    after update,
    after delete,
    after undelete
) {
    new LifePolicyTriggerHandler().run();
}