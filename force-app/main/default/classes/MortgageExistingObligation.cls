public with sharing class MortgageExistingObligation {
    public string obligationType { get; set; }
    public string description { get; set; }
    public decimal balanceSum { get; set; }
    public decimal monthlyPayment { get; set; }
    public Date obligationEndDate { get; set; }
    public MortgageExistingObligation(Mortgage_an_existing_obligation__c obli) {
        obligationType = obli.Obligation_Type__c;
        description = obli.Description__c;
        balanceSum = obli.Balance_Sum__c ?? 0;
        monthlyPayment = obli.Monthly_Payment__c;
        obligationEndDate = obli.End_Date__c;
    }
}