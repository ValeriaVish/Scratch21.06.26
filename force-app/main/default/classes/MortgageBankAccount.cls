public with sharing class MortgageBankAccount {
    public string bankAccountOwner { get; set; }
    public string bankAccountName { get; set; }
    public string bankBranch { get; set; }

    public MortgageBankAccount(Mortgage_Bank_Account__c bac) {
        bankAccountOwner = bac.Bank_Account_Owner__c;
        bankAccountName = bac.Bank_Account__r.Name;
        bankBranch = bac.Bank_Branch__r.Name;
    }
}