public with sharing class MortgageBorrowerSelector extends BaseSelector implements IMortgageBorrowerSelector {
    public List<Mortgage_borrower_family_member__c> getBorrowersByConsultId(
        string mortgageConsultId
    ) {
        return [
            SELECT
                Name_Of_borrower_family_member__c,
                ID_Number__c,
                ID_Issue_Date__c,
                toLabel(Gender__c),
                Phone__c,
                Birthdate__c,
                toLabel(Marital_Status__c),
                Email__c,
                Address__c,
                Number_Of_Children__c,
                Contact__r.Name,
                Contact__r.National_ID__c,
                Contact__r.ID_Issue_Date__c,
                toLabel(Contact__r.Gender__c),
                Contact__r.Phone,
                Contact__r.Birthdate,
                toLabel(Contact__r.Marital_Status__c),
                Contact__r.Email,
                Contact__r.MailingStreet,
                Contact__r.MailingCity,
                Contact__r.Number_Of_Childrens_Under_18__c
            FROM Mortgage_borrower_family_member__c
            WHERE Mortgage_Consult__c = :mortgageConsultId
            WITH USER_MODE
        ];
    }
}