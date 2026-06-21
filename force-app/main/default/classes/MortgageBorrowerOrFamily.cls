public without sharing class MortgageBorrowerOrFamily {
    public string fullName { get; set; }
    public string identificationNumber { get; set; }
    public Date idIssueDate { get; set; }
    public string gender { get; set; }
    public string phone { get; set; }
    public Date birthDate { get; set; }
    public string maritalStatus { get; set; }
    public string email { get; set; }
    public integer numberOfChildren { get; set; }
    public String borrowerStreet { get; set; }
    public string borrowerCity { get; set; }

    public MortgageBorrowerOrFamily(
        Mortgage_borrower_family_member__c mrtgFam
    ) {
        fullName = mrtgFam.Contact__r.Name;
        identificationNumber = mrtgFam.Contact__r.National_ID__c;
        idIssueDate = mrtgFam.Contact__r.ID_Issue_Date__c;
        gender = mrtgFam.Contact__r.Gender__c;
        phone = mrtgFam.Contact__r.Phone;
        birthDate = mrtgFam.Contact__r.Birthdate;
        maritalStatus = mrtgFam.Contact__r.Marital_Status__c;
        email = mrtgFam.Contact__r.Email;
        borrowerStreet = mrtgFam.Contact__r.MailingStreet;
        numberOfChildren = (Integer) mrtgFam.Contact__r.Number_Of_Childrens_Under_18__c;
        borrowerCity = mrtgFam.Contact__r.MailingCity;
    }
}