public with sharing class MockMortgageBorrowerSelector extends BaseSelector implements IMortgageBorrowerSelector {
    public List<Mortgage_borrower_family_member__c> getBorrowersByConsultId(
        string consultId
    ) {
        List<Mortgage_borrower_family_member__c> borrowers = new List<Mortgage_borrower_family_member__c>();
        for (integer i = 0; i <= 1; i++) {
            Mortgage_borrower_family_member__c mb = new Mortgage_borrower_family_member__c();
            mb.Name_Of_borrower_family_member__c = '';
            mb.ID_Number__c = '123478SF012';
            mb.ID_Issue_Date__c = Date.today().addYears(-5);
            mb.Gender__c = 'Male';
            mb.Phone__c = '+1234456789';
            mb.BirthDate__c = Date.today().addYears(-27);
            mb.Marital_Status__c = 'Single';
            mb.Email__c = 'test@mail.com';
            mb.Number_Of_Children__c = 6;
            borrowers.add(mb);
        }

        return borrowers;
    }
}