public with sharing class MortgageConsult {
    public string recordId { get; set; }
    public decimal allIncomeSum { get; set; }
    public decimal allObligationSum { get; set; }
    public decimal freeIncomeSum { get; set; }
    public string ownerName { get; set; }
    public string ownerPhoneNumber { get; set; }
    public string ownerEmail { get; set; }
    public string mortgageDealType { get; set; }
    public string mortgageAssetCity { get; set; }
    public decimal contractPrice { get; set; }
    public decimal mortgageSumNeeded { get; set; }
    public decimal mortgageSumByContractPrice {
        get {
            return mortgageSumNeeded != null &&
                contractPrice != null &&
                contractPrice != 0
                ? (mortgageSumNeeded / contractPrice) * 100
                : 0;
        }
    }

    public MortgageConsult(Mortgage_Consult__c mcRecord) {
        allIncomeSum = mcRecord.All_incomes_Sum__c ?? 0;
        allObligationSum = mcRecord.All_Obligations_Sum__c ?? 0;
        contractPrice = mcRecord.Contract_Price__c ?? 0;
        freeIncomeSum = mcRecord.Free_Income_Sum__c ?? 0;
        mortgageDealType = mcRecord.Deal_Type__c;
        ownerName = mcRecord.Owner.Name;
        ownerPhoneNumber = mcRecord.Owner.Phone;
        mortgageAssetCity = mcRecord.Mortgage_Asset_City__c;
        mortgageSumNeeded = mcRecord.Mortgage_Sum_Needed__c;
        ownerEmail = mcRecord.Owner.Email;
        recordId = mcRecord.Id;
    }
}