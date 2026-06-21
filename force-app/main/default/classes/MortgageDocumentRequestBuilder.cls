public without sharing class MortgageDocumentRequestBuilder {
    public MortgageConsult mortgageConsult { get; set; }
    public List<MortgageBorrowerOrFamily> mortgageBorrowers { get; set; }
    public List<MortgageEmploymentOrIncome> mortgageEmployments { get; set; }
    public List<MortgageBankAccount> mortgageBankAccounts { get; set; }
    public List<MortgageExistingObligation> mortgageExistingObligations {
        get;
        set;
    }

    public MortgageDocumentRequestBuilder(Mortgage_Consult__c mortgageCon) {
        this.mortgageConsult = new MortgageConsult(mortgageCon);
        mortgageBorrowers = new List<MortgageBorrowerOrFamily>();
        mortgageEmployments = new List<MortgageEmploymentOrIncome>();
        mortgageBankAccounts = new List<MortgageBankAccount>();
        mortgageExistingObligations = new List<MortgageExistingObligation>();
    }

    public MortgageDocumentRequestBuilder populateBankAccounts(
        List<Mortgage_Bank_Account__c> bankAccounts
    ) {
        if (!bankAccounts?.isEmpty()) {
            for (Mortgage_Bank_Account__c bac : bankAccounts) {
                mortgageBankAccounts.add(new MortgageBankAccount(bac));
            }
        }
        return this;
    }

    public MortgageDocumentRequestBuilder populateBorrowers(
        List<Mortgage_borrower_family_member__c> borrowers
    ) {
        if (!borrowers?.isEmpty()) {
            for (Mortgage_borrower_family_member__c mbf : borrowers) {
                mortgageBorrowers.add(new MortgageBorrowerOrFamily(mbf));
            }
        }
        return this;
    }
    public MortgageDocumentRequestBuilder populateEmployments(
        List<Mortgage_employment_income__c> incomes
    ) {
        if (!incomes?.isEmpty()) {
            for (Mortgage_Employment_Income__c inc : incomes) {
                mortgageEmployments.add(new MortgageEmploymentOrIncome(inc));
            }
        }
        return this;
    }
    public MortgageDocumentRequestBuilder populateExistingObligations(
        List<Mortgage_an_existing_obligation__c> oblis
    ) {
        if (!oblis?.isEmpty()) {
            for (Mortgage_an_existing_obligation__c obl : oblis) {
                mortgageExistingObligations.add(
                    new MortgageExistingObligation(obl)
                );
            }
        }
        return this;
    }

    public CreateGoogleDocumentPayload getPayload() {
        CreateGoogleDocumentPayload payload = new CreateGoogleDocumentPayload(
                this.mortgageConsult
            )
            .populateBankAccounts(this.mortgageBankAccounts)
            .populateBorrowers(this.mortgageBorrowers)
            .populateEmployments(this.mortgageEmployments)
            .populateExistingObligation(this.mortgageExistingObligations);

        return payload;
    }
}