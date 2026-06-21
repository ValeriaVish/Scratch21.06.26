public interface IMortgageObligationSelector {
    List<Mortgage_an_existing_obligation__c> getObligationsByConsultId(
        string consultId
    );
}