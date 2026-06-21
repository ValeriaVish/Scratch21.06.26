public with sharing class MortgageEmploymentSelector extends BaseSelector implements IMortgageEmploymentSelector {
    public List<Mortgage_employment_income__c> getEmploymentsByConsultId(
        string consultId
    ) {
        return [
            SELECT
                Name,
                Employer__c,
                Role__c,
                Monthly_Net_income__c,
                Start_Work_Date__c,
                toLabel(RecordType.Name),
                Mortgage_Family_Members__r.Contact__r.Name
            FROM Mortgage_employment_income__c
            WHERE Mortgage_Consult__c = :consultId
            WITH USER_MODE
        ];
    }
}