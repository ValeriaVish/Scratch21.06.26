// Education Fund (קרן השתלמות) API Payload Builder
// Constructs the 2Team "Engine - input" payload for Hishtalmut calculations.
// Mirrors providentFundPayloadBuilder.js shape, differs on MuzarType=2 and fund lookup.

import { EDUCATION_FUND_DATA } from './educationFundConfig';

// MuzarType = 2 for Education Fund (Hishtalmut); = 1 for Provident / Investment Provident
const MUZAR_TYPE_EDUCATION = 2;

// Gemel/Hishtalmut default yield rate (NOT pension's 0.0438)
const API_DEFAULT_RATE_YIELD = 0.04;

const SF_SALARY_CODE_FREELANCER = '1';

/**
 * Builds the Hishtalmut API payload from form data.
 *
 * Field selection per Sheet 1 "Engine - input":
 *   MuzarType=2 (hardcoded), OzarCode=kerenNo, BirthDate, Gender, JoinDate,
 *   BalanceForKizva, BalanceForCapital, Salary, FreelancerDeposit, RetireAge,
 *   SalaryCode, RateYield=0.04, ManagementFeeOf{Monthly,Accumulated}Amount,
 *   CompensationAllocationPercentage, Employer/EmployeeAllocationPercentage,
 *   GuaranteedRate=0 / GuaranteedRatePercentage=0.0 (TBD — 2Team feedback).
 *
 * InsuranceAmount is NOT RELEVANT for Hishtalmut — not sent.
 *
 * @param {Object} formData - The form data from educationFundCalculatorForm
 * @returns {Object} - API-ready payload for submitCalculateJob
 */
export function buildEducationFundPayload(formData) {
    const copy = { ...formData };

    // MuzarType: computed from record type at the LWC level
    copy.MuzarType = MUZAR_TYPE_EDUCATION;

    // OzarCode = XML <ID> = kerenNo on each fund entry
    const fundEntry = EDUCATION_FUND_DATA[copy.KerenNo];
    copy.OzarCode = fundEntry
        ? Number(fundEntry.kerenNo)
        : Number(copy.KerenNo);

    // Dates: 2Team expects ISO 8601 UTC
    copy.BirthDate = toISO8601(copy.BirthDate);
    copy.JoinDate = toISO8601(copy.JoinDate);

    // Rate: fixed 4% for Hishtalmut
    copy.RateYield = API_DEFAULT_RATE_YIELD;

    // Numeric casts
    copy.BalanceForKizva = Number(copy.BalanceForKizva) || 0;
    copy.BalanceForCapital = Number(copy.BalanceForCapital) || 0;
    copy.RetireAge = Number(copy.RetireAge) || 0;
    copy.EmployeeAllocationPercentage =
        Number(copy.EmployeeAllocationPercentage) || 0;
    copy.EmployerAllocationPercentage =
        Number(copy.EmployerAllocationPercentage) || 0;
    // CompensationAllocationPercentage: typically 0 for Hishtalmut — send 0 when absent
    copy.CompensationAllocationPercentage =
        Number(copy.CompensationAllocationPercentage) || 0;
    copy.ManagementFeeOfAccumulatedAmount =
        Number(copy.ManagementFeeOfAccumulatedAmount) || 0;
    copy.ManagementFeeOfMonthlyAmount =
        Number(copy.ManagementFeeOfMonthlyAmount) || 0;

    // Zero out the inactive salary field based on employee type.
    if (String(copy.SalaryCode) === SF_SALARY_CODE_FREELANCER) {
        copy.Salary = 0;
    } else {
        copy.FreelancerDeposit = 0;
    }
    copy.Salary = Number(copy.Salary) || 0;
    copy.FreelancerDeposit = Number(copy.FreelancerDeposit) || 0;

    // Numeric casts for fields the API expects as numbers
    copy.Gender = Number(copy.Gender) || 0;
    copy.SalaryCode = Number(copy.SalaryCode) || 0;

    // Required API fields not present in form data.
    // 2Team convention: empty string fields must be sent as '0', not ''.
    copy.IdentifierLevel2 = '0';
    copy.IdentifierLevel3 = '0';
    copy.InsuranceAmount = 0;

    // GuaranteedRate / GuaranteedRatePercentage — TBD per 2Team. Default 0 / 0.0.
    copy.GuaranteedRate = 0;
    copy.GuaranteedRatePercentage = 0.0;

    // Fields not consumed by the Hishtalmut engine — strip entirely
    delete copy.actionType;
    delete copy.FamilyMemberChildren;
    delete copy.RelatedPersons;
    delete copy.FamilyState;
    delete copy.VAT;
    delete copy.policyId;
    delete copy.policyName;
    delete copy.policyNumber;
    delete copy.personName;
    delete copy.InsuranceName;
    delete copy.InsuranceRoute;
    delete copy.BalanceForPension; // renamed → BalanceForKizva for Hishtalmut
    delete copy.Insurance_Amount__c;
    delete copy.SpouseGender;
    delete copy.SpouseFirstName;
    delete copy.SpouseLastName;
    delete copy.SpousePid;
    delete copy.SpouseBirthDate;
    delete copy.HasSecondaryInsured;
    delete copy.IsSmoking;
    delete copy.PolicyStatus;
    delete copy.FundType;
    delete copy.InvestmentRoutes;
    delete copy.RecordType;
    delete copy.MedicalSupplement;
    delete copy.DiscountPercentage;
    delete copy.IsRelease;
    delete copy.Balances; // raw Balance__c rows from Apex — aggregated into BalanceForKizva/Capital in set policyData()
    delete copy.KerenNo; // UI-only field; API uses OzarCode
    delete copy.PredictedAllowance;
    delete copy.EmploymentStatus;
    delete copy.PensionEndInsuranceAgeWcf;
    delete copy.PolicyPresetId;
    delete copy.IsPensionDisabilityProgressWcf;
    delete copy.IsPensionDisabilityFrancescaWcf;
    delete copy.IsPensionDisabilityConcessionWcf;
    delete copy.IsPensionRiskConcessionWcf;
    delete copy.AssurancePaymentsWcf;

    return copy;
}

function toISO8601(dateStr) {
    if (!dateStr) return null;
    return `${dateStr}T00:00:00.000Z`;
}