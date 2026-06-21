public interface IMortgageBankAccountSelector {
    List<Mortgage_Bank_Account__c> getBankAccountsByConsultId(string consultId);
}