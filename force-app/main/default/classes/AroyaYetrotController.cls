public with sharing class AroyaYetrotController {
    @suppresswarnings('pmd.CognitiveComplexity')
    @AuraEnabled(cacheable=true)
    public static List<ProFin__AroyaBalance__c> getYetrotData(Id contactId) {
        List<ProFin__AroyaBalance__c> balanceList = [
            SELECT
                ProFin__Pension_Cur__c,
                ProFin__Insurance_Cur__c,
                ProFin__Provident_Funds_Cur__c,
                ProFin__Advanced_Study_Cur__c,
                ProFin__Prat_Cur__c,
                ProFin__Total_Cur__c,
                ProFin__Widower_Cur__c,
                ProFin__Life_Cur__c,
                ProFin__Work_Ability_Cur__c,
                ProFin__Mortgage_Cur__c,
                ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c,
                ProFin__Cumulative_Forecast_With_Premium_Cur__c,
                ProFin__Total_Accumulation_Cur__c,
                ProFin__Child_Cur__c,
                ProFin__Old_Age_Cur__c,
                ProFin__Mobility_Opportunity_Cur__c,
                Profin__Accumulation_Cur__c
            FROM ProFin__AroyaBalance__c
            WHERE ProFin__Insured_Person__c = :contactId
            WITH USER_MODE
        ];

        return balanceList;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    @AuraEnabled(cacheable=true)
    public static List<ProFin__AroyaBalance__c> getFinanceYetrotData(
        Id financeId
    ) {
        List<ProFin__AroyaBalance__c> balanceList = [
            SELECT
                ProFin__Finance_Consult__c,
                ProFin__Pension_Cur__c,
                ProFin__Insurance_Cur__c,
                ProFin__Provident_Funds_Cur__c,
                ProFin__Advanced_Study_Cur__c,
                ProFin__Prat_Cur__c,
                ProFin__Total_Cur__c,
                ProFin__Widower_Cur__c,
                ProFin__Life_Cur__c,
                ProFin__Work_Ability_Cur__c,
                ProFin__Mortgage_Cur__c,
                ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c,
                ProFin__Cumulative_Forecast_With_Premium_Cur__c,
                ProFin__Total_Accumulation_Cur__c,
                ProFin__Child_Cur__c,
                ProFin__Old_Age_Cur__c,
                ProFin__Mobility_Opportunity_Cur__c,
                Profin__Accumulation_Cur__c
            FROM ProFin__AroyaBalance__c
            WHERE ProFin__Finance_Consult__c = :financeId
            WITH USER_MODE
        ];

        for (ProFin__AroyaBalance__c balance : balanceList) {
            balance.ProFin__Pension_Cur__c = balance.ProFin__Pension_Cur__c ==
                null
                ? 0
                : balance.ProFin__Pension_Cur__c;
            balance.ProFin__Insurance_Cur__c = balance.ProFin__Insurance_Cur__c ==
                null
                ? 0
                : balance.ProFin__Insurance_Cur__c;
            balance.ProFin__Provident_Funds_Cur__c = balance.ProFin__Provident_Funds_Cur__c ==
                null
                ? 0
                : balance.ProFin__Provident_Funds_Cur__c;
            balance.ProFin__Advanced_Study_Cur__c = balance.ProFin__Advanced_Study_Cur__c ==
                null
                ? 0
                : balance.ProFin__Advanced_Study_Cur__c;
            balance.ProFin__Prat_Cur__c = balance.ProFin__Prat_Cur__c == null
                ? 0
                : balance.ProFin__Prat_Cur__c;
            balance.ProFin__Total_Cur__c = balance.ProFin__Total_Cur__c == null
                ? 0
                : balance.ProFin__Total_Cur__c;
            balance.ProFin__Widower_Cur__c = balance.ProFin__Widower_Cur__c ==
                null
                ? 0
                : balance.ProFin__Widower_Cur__c;
            balance.ProFin__Life_Cur__c = balance.ProFin__Life_Cur__c == null
                ? 0
                : balance.ProFin__Life_Cur__c;
            balance.ProFin__Work_Ability_Cur__c = balance.ProFin__Work_Ability_Cur__c ==
                null
                ? 0
                : balance.ProFin__Work_Ability_Cur__c;
            balance.ProFin__Mortgage_Cur__c = balance.ProFin__Mortgage_Cur__c ==
                null
                ? 0
                : balance.ProFin__Mortgage_Cur__c;
            balance.ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c = balance.ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c ==
                null
                ? 0
                : balance.ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c;
            balance.ProFin__Cumulative_Forecast_With_Premium_Cur__c = balance.ProFin__Cumulative_Forecast_With_Premium_Cur__c ==
                null
                ? 0
                : balance.ProFin__Cumulative_Forecast_With_Premium_Cur__c;
            balance.ProFin__Total_Accumulation_Cur__c = balance.ProFin__Total_Accumulation_Cur__c ==
                null
                ? 0
                : balance.ProFin__Total_Accumulation_Cur__c;
            balance.ProFin__Child_Cur__c = balance.ProFin__Child_Cur__c == null
                ? 0
                : balance.ProFin__Child_Cur__c;
            balance.ProFin__Old_Age_Cur__c = balance.ProFin__Old_Age_Cur__c ==
                null
                ? 0
                : balance.ProFin__Old_Age_Cur__c;
            balance.ProFin__Mobility_Opportunity_Cur__c = balance.ProFin__Mobility_Opportunity_Cur__c ==
                null
                ? 0
                : balance.ProFin__Mobility_Opportunity_Cur__c;
            balance.Profin__Accumulation_Cur__c = balance.Profin__Accumulation_Cur__c ==
                null
                ? 0
                : balance.Profin__Accumulation_Cur__c;
        }

        return balanceList;
    }
}