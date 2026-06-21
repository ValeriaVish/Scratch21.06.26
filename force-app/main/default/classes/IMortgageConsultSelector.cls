public interface IMortgageConsultSelector {
    List<Mortgage_Consult__c> getRecordById(set<string> recordIds);
}