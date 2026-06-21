public with sharing class MortgageEmploymentOrIncome {
    public string familyMembersName { get; set; }
    public string employer { get; set; }
    public string recordTypeName { get; set; }
    public string role { get; set; }
    public decimal monthlyIncome { get; set; }
    public Date startWorkDate { get; set; }
    public MortgageEmploymentOrIncome(Mortgage_employment_income__c empl) {
        familyMembersName = empl.Mortgage_Family_Members__r.Contact__r.Name;
        employer = empl.Employer__c;
        role = empl.Role__c;
        monthlyIncome = empl.Monthly_Net_income__c;
        startWorkDate = empl.Start_Work_Date__c;
        recordTypeName = empl.RecordType.Name;
    }
}