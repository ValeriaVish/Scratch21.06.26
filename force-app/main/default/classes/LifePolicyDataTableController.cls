public with sharing class LifePolicyDataTableController {
    @AuraEnabled(cacheable=true)
    public static List<ProFin__Life_Policy__c> getRelatedLifePolicies(
        Id FinanceConsultId,
        Long nocache
    ) {
        List<ProFin__Life_Policy__c> lifePolicies = [
            SELECT
                Id,
                ProFin__Potential__c,
                Name,
                ProFin__Policy_Number__c,
                ProFin__Agent_Recommendations__c,
                ProFin__Carrier__r.Name,
                Total_Management_Fee_Rate_from_Deposits__c,
                Total_Management_Fee_Rate_from_Savings__c,
                Investment_Routes__c,
                ProFin__Carrier__c
            FROM ProFin__Life_Policy__c
            WHERE ProFin__Potential__c = :financeConsultId
        ];
        return lifePolicies;
    }
}