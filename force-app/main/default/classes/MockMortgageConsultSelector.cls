public with sharing class MockMortgageConsultSelector implements IMortgageConsultSelector {
    public List<Mortgage_Consult__c> getRecordById(set<string> recordIds) {
        List<Mortgage_Consult__c> mortgages = new List<Mortgage_Consult__c>();
        for (string recordId : recordIds) {
            Mortgage_Consult__c mc = new Mortgage_Consult__c();
            mc.Id = recordId;
            mc.Contract_Price__c = 800;
            mc.Deal_Type__c = 'Recycle';
            mc.Phone__c = '+1234567890';
            mc.Mortgage_Asset_City__c = 'Tel Haviv';
            mc.Mortgage_Sum_Needed__c = 500;
            mc.Email__c = 'test@email.com';
            mortgages.add(mc);
        }
        return mortgages;
    }
}