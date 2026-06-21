public interface IMortgageEmploymentSelector {
    List<Mortgage_employment_income__c> getEmploymentsByConsultId(
        string consultId
    );
}