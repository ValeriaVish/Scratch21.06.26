trigger ElementaryPolicyTrigger on Elementary_Policy__c(
    after insert,
    after update,
    after delete,
    after undelete
) {
    new ElementaryPolicyTriggerHandler().run();
}