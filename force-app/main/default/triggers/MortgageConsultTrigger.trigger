trigger MortgageConsultTrigger on Mortgage_Consult__c(
    before insert,
    before update,
    after insert,
    after update
) {
    new MortgageConsultTriggerHandler().run();
}