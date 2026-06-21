public with sharing class MockMortgageBankAccountSelector extends BaseSelector implements IMortgageBankAccountSelector {
    public List<Mortgage_Bank_Account__c> getBankAccountsByConsultId(
        string consultId
    ) {
        List<Mortgage_Bank_Account__c> accounts = new List<Mortgage_Bank_Account__c>();
        for (integer i = 0; i <= 2; i++) {
            Mortgage_Bank_Account__c bankAccount = new Mortgage_Bank_Account__c();
            bankAccount.Account_Number__c = 123456789 + i;
            bankAccount.Bank_Account_Owner__c = 'Test BankAccount ' + i;
            bankAccount.Bank_Branch__c = TestUtility.getFakeId(
                Account.SobjectType
            );
            accounts.add(bankAccount);
        }
        return accounts;
    }
}