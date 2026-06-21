public with sharing class MortgageBankAccountSelector extends BaseSelector implements IMortgageBankAccountSelector {
    public List<Mortgage_Bank_Account__c> getBankAccountsByConsultId(
        string consultId
    ) {
        return [
            SELECT
                Name,
                Bank_Account_Owner__c,
                Account_Number__c,
                Bank_Branch__c,
                Bank_Account__r.Name,
                Bank_Branch__r.Name
            FROM Mortgage_Bank_Account__c
            WHERE Mortgage_Consult__c = :consultId
            WITH USER_MODE
        ];
    }
}