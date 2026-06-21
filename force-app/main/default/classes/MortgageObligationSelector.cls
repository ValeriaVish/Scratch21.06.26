public with sharing class MortgageObligationSelector extends BaseSelector implements IMortgageObligationSelector {
    public List<Mortgage_an_existing_obligation__c> getObligationsByConsultId(
        string consultId
    ) {
        return [
            SELECT
                toLabel(Obligation_Type__c),
                Description__c,
                Balance_Sum__c,
                End_Date__c,
                Monthly_Payment__c
            FROM Mortgage_an_existing_obligation__c
            WHERE Mortgage_Consult__c = :consultId
            WITH USER_MODE
        ];
    }
}