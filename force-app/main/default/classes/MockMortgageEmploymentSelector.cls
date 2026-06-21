public with sharing class MockMortgageEmploymentSelector extends BaseSelector implements IMortgageEmploymentSelector {
    public List<Mortgage_employment_income__c> getEmploymentsByConsultId(
        string consultId
    ) {
        List<Mortgage_employment_income__c> employments = new List<Mortgage_employment_income__c>();
        for (integer i = 0; i <= 2; i++) {
            Mortgage_employment_income__c employment = new Mortgage_employment_income__c();
            employment.Name = 'Test Employment';
            employment.Employer__c = 'Test Employer ' + i;
            employment.Role__c = 'Facility Manager';
            employment.Monthly_Net_income__c = 6900;
            employment.Start_Work_Date__c = Date.today().addDays(-200);
            employment.RecordTypeId = Mortgage_employment_income__c.SobjectType.getDescribe()
                .getRecordTypeInfosByDeveloperName()
                .get('Additional_Income')
                .getRecordTypeId();
            //employment.RecordType.Name ='Additional_Income';
            employments.add(employment);
        }
        return employments;
    }
}