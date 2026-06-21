public with sharing class AroyaInsightsController {
    @AuraEnabled(cacheable=true)
    public static List<AroyaInsight__c> getInsightsData(Id contactId) {
        return [
            SELECT
                Benefit__c,
                Carrier2__r.Name,
                Life_Policy__r.Name,
                Policy_Number__c,
                Product_Type__c,
                Policy_Status__c,
                Policy_Type__c,
                Insight_Text__c,
                Carrier2__r.Id,
                Life_Policy__r.Id,
                main_Text__c
            FROM AroyaInsight__c
            WHERE Insured_Person__c = :contactId
            WITH USER_MODE
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<AroyaInsight__c> getFinanceInsightsData(Id financeId) {
        return [
            SELECT
                Finance_Consult__c,
                Benefit__c,
                Carrier2__r.Name,
                Life_Policy__r.Name,
                Policy_Number__c,
                Product_Type__c,
                Policy_Status__c,
                Policy_Type__c,
                Insight_Text__c,
                Carrier2__r.Id,
                Life_Policy__r.Id,
                main_Text__c
            FROM AroyaInsight__c
            WHERE Finance_Consult__c = :financeId
            WITH USER_MODE
        ];
    }
}