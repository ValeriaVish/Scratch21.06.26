public with sharing class FinanceConsultService {
    public List<Finance_Consult__c> getRelatedFinanceConsults(
        Set<Id> financeConsultIdSet
    ) {
        List<Finance_Consult__c> finanaceConsults = [
            SELECT Id, Name, Phone__c
            FROM Finance_Consult__c
            WHERE Id = :financeConsultIdSet
            WITH USER_MODE
        ];
        return finanaceConsults;
    }
}