/**
 * @description Derivation helpers for Gemel/Hishtalmut calculation form data.
 *
 * Parallel to PensionFundIdentityParser — keeps PoliciesController thin by
 * isolating encoded-field parsing and Tier-B form-key population for the three
 * Gemel/Hishtalmut record types:
 *   - Provident_Funds       (קופת גמל להשקעה / גמל)
 *   - Investment_Provident_Fund
 *   - Education_Fund        (קרן השתלמות)
 *
 * NOTE: Balance aggregation (BalanceForKizva / BalanceForCapital) intentionally
 * lives in the LWC set policyData() — it is form-layer business semantics over
 * user-editable fields, not encoded-field parsing.
 */
public without sharing class PratCalculatorGemelHishtalmutParser {
    /**
     * @description Returns true when the record type developer name belongs to
     * the Gemel/Hishtalmut family.
     */
    public static Boolean isGemelHishtalmut(String devName) {
        return devName == 'Provident_Funds' ||
            devName == 'Investment_Provident_Fund' ||
            devName == 'Education_Fund';
    }

    /**
     * @description Populates Tier-B form keys on the result map.
     *
     * These keys are consumed by FormsProvidentFundSnapshotBuilder and
     * FormsEducationFundSnapshotBuilder, which are designed as "pure JSON
     * transformers with zero SOQL". They read these values from existedPolicyForm
     * at Forms save-time, so they must be present in the calculator form data
     * returned at calculator open-time.
     *
     * Keys populated:
     *   AgentNumber              — Agent_Number__r.Agent_Number_in_the_Insure__c
     *   MonthlyDeposit           — Life_Policy__c.Deposit_Amount__c
     *   PredictedAllowance       — Life_Policy__c.Old_Age_Pension_Amount__c (Gemel; null ok for Hishtalmut)
     *   EmploymentStatus         — Insured_Person__r.Employment_Status__c (drives FundStatus enum)
     *   PensionEndInsuranceAgeWcf — Policy_Coverage__c.Old_Age_Pension_Retirement_Age__c
     *                               (falls back to Life_Policy__c.Retirement_Age__c)
     *   PolicyPresetId           — Life_Policy__c.twoTeamAPI_PolicyPresetId__c (formula field)
     *
     * @param result  The form data map being built by getCalculationFormData
     * @param policy  The queried Life_Policy__c record (must include Tier-B fields)
     * @param covers  Policy_Coverage__c records (LIMIT 1 in caller)
     */
    public static void populateTierBKeys(
        Map<String, Object> result,
        Life_Policy__c policy,
        List<Policy_Coverage__c> covers
    ) {
        result.put(
            'AgentNumber',
            policy.Agent_Number__r?.Agent_Number_in_the_Insure__c != null
                ? String.valueOf(
                      policy.Agent_Number__r.Agent_Number_in_the_Insure__c
                  )
                : null
        );

        result.put('MonthlyDeposit', policy.Deposit_Amount__c);

        result.put('PredictedAllowance', policy.Old_Age_Pension_Amount__c);

        result.put(
            'EmploymentStatus',
            policy.Insured_Person__r?.Employment_Status__c
        );

        Decimal endInsuranceAge = !covers.isEmpty() &&
            covers[0].Old_Age_Pension_Retirement_Age__c != null
            ? covers[0].Old_Age_Pension_Retirement_Age__c
            : policy.Retirement_Age__c;
        result.put('PensionEndInsuranceAgeWcf', endInsuranceAge);

        result.put('PolicyPresetId', policy.twoTeamAPI_PolicyPresetId__c);
    }
}