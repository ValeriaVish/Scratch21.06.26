public with sharing class MockMortgageObligationSelector extends BaseSelector implements IMortgageObligationSelector {
    public List<Mortgage_an_existing_obligation__c> getObligationsByConsultId(
        string consultId
    ) {
        List<Mortgage_an_existing_obligation__c> obligations = new List<Mortgage_an_existing_obligation__c>();
        for (integer i = 0; i <= 2; i++) {
            Mortgage_an_existing_obligation__c obli = new Mortgage_an_existing_obligation__c();
            obli.Obligation_Type__c = 'Loan';
            obli.Description__c = 'Test Description';
            obli.Balance_Sum__c = 800;
            obli.Monthly_Payment__c = 54 * i + 0.234;
            obli.End_Date__c = Date.today().addDays(100);
            obligations.add(obli);
        }
        return obligations;
    }
}