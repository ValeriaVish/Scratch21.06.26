public with sharing class MortgageConsultSelector extends BaseSelector implements IMortgageConsultSelector {
    private static final Schema.SObjectType MORTGAGE_CONSULT_TYPE = Mortgage_Consult__C.SobjectType;

    public List<Mortgage_Consult__c> getRecordById(set<string> recordIds) {
        return [
            SELECT
                All_incomes_Sum__c,
                All_Obligations_Sum__c,
                Contract_Price__c,
                Free_Income_Sum__c,
                toLabel(Deal_Type__c),
                Phone__c,
                Mobile_Phone__c,
                Mortgage_Asset_City__c,
                Mortgage_Sum_Needed__c,
                Owner.Email,
                Id,
                Owner.Name,
                Owner.Phone
            FROM Mortgage_Consult__c
            WHERE Id IN :recordIds
            WITH USER_MODE
        ];
    }
}