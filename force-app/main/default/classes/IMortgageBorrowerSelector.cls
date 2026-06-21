public interface IMortgageBorrowerSelector {
    List<Mortgage_borrower_family_member__c> getBorrowersByConsultId(
        string mortgageConsultId
    );
}