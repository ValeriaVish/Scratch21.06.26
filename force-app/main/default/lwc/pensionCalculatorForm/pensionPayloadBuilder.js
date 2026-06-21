// Pension API Payload Builder
// Constructs the complete 2Team API payload for Pension Fund calculations.
// Mirrors the pattern of riskPayloadBuilder.js in riskCalculatorForm.

import { PENSION_FUND_DATA } from './pensionConfig';

// Salesforce picklist values
const SF_POLICY_STATUS_TEMPORARY_RISK = '4';
const SF_RELATION_SPOUSE = '1';
const SF_SALARY_CODE_FREELANCER = '1';

// 2Team API constants
const API_DEFAULT_RATE_YIELD = 0.0438;
const API_NULL_DATE_PLACEHOLDER = '0001-01-01T00:00:00.000Z';

/**
 * Builds the complete Pension API payload from form data.
 *
 * formData.KerenNo holds the PENSION_FUND_DATA key (e.g. '168', '671').
 * The API expects the numeric kerenNo value (e.g. 168, 671), which is stored as
 * PENSION_FUND_DATA[key].kerenNo.
 *
 * formData.InsuranceRoute already holds the InsuranceRouteNumber string (e.g. '101').
 *
 * @param {Object} formData - The form data object from pensionCalculatorForm
 * @returns {Object} - API-ready payload for submitCalculateJob
 */
export function buildPensionPayload(formData) {
    const copy = { ...formData };

    // Deep copy RelatedPersons with birthdate ISO conversion and null handling
    if (Array.isArray(copy.RelatedPersons)) {
        copy.RelatedPersons = copy.RelatedPersons.map((person) => ({
            Birthdate: toISO8601(person.Birthdate) ?? '',
            FirstName: person.FirstName || null,
            LastName: person.LastName || null,
            isMale: person.isMale,
            Pid: person.Pid || null,
            RelationToClient: person.RelationToClient
        }));
    }

    // FamilyState: 0=has Secondary Insured, 1=no Secondary Insured
    // Driven by policy.Secondary_Insured__c (via HasSecondaryInsured from Apex) for "change" flow,
    // or by RelatedPersons spouse entry for "add" flow.
    const hasSecondaryInsured =
        copy.HasSecondaryInsured === true ||
        (Array.isArray(copy.RelatedPersons) &&
            copy.RelatedPersons.some(
                (p) => String(p.RelationToClient) === SF_RELATION_SPOUSE
            ));
    copy.FamilyState = hasSecondaryInsured ? 0 : 1;

    // spouseBirthDate: top-level field required by 2Team pension API.
    // Extract from the spouse entry in RelatedPersons (already ISO-formatted above).
    // If the spouse has only a Birthdate (no name/pid), remove them from RelatedPersons
    // since the API consumes spouse data via spouseBirthDate, not via the array.
    const spouseIdx = Array.isArray(copy.RelatedPersons)
        ? copy.RelatedPersons.findIndex(
              (p) => String(p.RelationToClient) === SF_RELATION_SPOUSE
          )
        : -1;
    const spouseEntry = spouseIdx >= 0 ? copy.RelatedPersons[spouseIdx] : null;
    copy.spouseBirthDate = spouseEntry?.Birthdate || API_NULL_DATE_PLACEHOLDER;
    if (
        spouseEntry &&
        !spouseEntry.FirstName &&
        !spouseEntry.LastName &&
        !spouseEntry.Pid
    ) {
        copy.RelatedPersons.splice(spouseIdx, 1);
    }
    // Remove stale PascalCase field that came from Apex (SpouseBirthDate)
    delete copy.SpouseBirthDate;

    // Dates: 2Team expects ISO 8601 UTC
    copy.BirthDate = toISO8601(copy.BirthDate);
    copy.JoinDate = toISO8601(copy.JoinDate);

    // RateYield: hardcoded default - TODO: will come from user input in a future version
    copy.RateYield = API_DEFAULT_RATE_YIELD;

    // KerenNo: formData.KerenNo is the PENSION_FUND_DATA key (always equals the KerenNo string).
    // Resolve to the actual numeric kerenNo expected by the 2Team API.
    const fundEntry = PENSION_FUND_DATA[copy.KerenNo];
    copy.KerenNo = fundEntry ? fundEntry.kerenNo : copy.KerenNo;

    // InsuranceRoute: formData.InsuranceRoute is the InsuranceRouteNumber string - pass through directly.

    // Numeric fields: Apex casts Salary/FreelancerDeposit/Gender/SalaryCode, but the remaining
    // fields come as strings from the ADD flow (empty form). Cast them all to the correct types
    // so the 2Team Python engine receives the same shape regardless of ADD vs CHANGE flow.
    copy.BalanceForPension = Number(copy.BalanceForPension) || 0;
    copy.RetireAge = Number(copy.RetireAge) || 0;
    copy.EmployeeAllocationPercentage =
        Number(copy.EmployeeAllocationPercentage) || 0;
    copy.EmployerAllocationPercentage =
        Number(copy.EmployerAllocationPercentage) || 0;
    copy.CompensationAllocationPercentage =
        Number(copy.CompensationAllocationPercentage) || 0;
    copy.ManagementFeeOfAccumulatedAmount =
        Number(copy.ManagementFeeOfAccumulatedAmount) || 0;
    copy.ManagementFeeOfMonthlyAmount =
        Number(copy.ManagementFeeOfMonthlyAmount) || 0;
    copy.AssurancePaymentsWcf = Number(copy.AssurancePaymentsWcf) || 0;

    // WCF boolean fields: Apex sends true/false booleans; ADD flow initialises them as "".
    // Normalise to boolean so the Python engine receives the correct type.
    copy.IsPensionRiskConcessionWcf =
        copy.IsPensionRiskConcessionWcf === true ||
        copy.IsPensionRiskConcessionWcf === 'true';
    copy.IsPensionDisabilityConcessionWcf =
        copy.IsPensionDisabilityConcessionWcf === true ||
        copy.IsPensionDisabilityConcessionWcf === 'true';
    copy.IsPensionDisabilityFrancescaWcf =
        copy.IsPensionDisabilityFrancescaWcf === true ||
        copy.IsPensionDisabilityFrancescaWcf === 'true';
    copy.IsPensionDisabilityProgressWcf =
        copy.IsPensionDisabilityProgressWcf === true ||
        copy.IsPensionDisabilityProgressWcf === 'true';

    // WCF numeric field: Apex sends as Decimal; ADD flow sends as string "67".
    copy.PensionEndInsuranceAgeWcf =
        Number(copy.PensionEndInsuranceAgeWcf) || 0;

    // Hardcoded values required by 2Team pension calculator API
    copy.cancel5YearsLimitField = true;

    // Zero out the inactive salary field based on employee type so the API
    // receives only the relevant value, without mutating the form state.
    // Freelancer (SalaryCode '1') has FreelancerDeposit → zero out Salary.
    // Employee (SalaryCode '0') has Salary → zero out FreelancerDeposit.
    if (String(copy.SalaryCode) === SF_SALARY_CODE_FREELANCER) {
        copy.Salary = 0;
    } else {
        copy.FreelancerDeposit = 0;
    }
    copy.FreelancerDeposit = Number(copy.FreelancerDeposit) || 0;
    // temporaryRisk: true when Policy_Status__c == POLICY_STATUS_TEMPORARY_RISK
    copy.temporaryRisk =
        String(copy.PolicyStatus) === SF_POLICY_STATUS_TEMPORARY_RISK;

    // Fields not consumed by 2Team pension calculator API - omit entirely
    delete copy.actionType;
    delete copy.FamilyMemberChildren;
    delete copy.VAT;
    delete copy.MedicalSupplement;
    delete copy.policyId;
    delete copy.policyName;
    delete copy.policyNumber;
    delete copy.personName;
    delete copy.InsuranceName;
    delete copy.SpouseGender;
    delete copy.SpouseFirstName;
    delete copy.SpouseLastName;
    delete copy.SpousePid;
    delete copy.HasSecondaryInsured;
    delete copy.IsSmoking;
    delete copy.PolicyStatus;
    delete copy.FundType;
    delete copy.InvestmentRoutes;

    return copy;
}

function toISO8601(dateStr) {
    if (!dateStr) return null;
    return `${dateStr}T00:00:00.000Z`;
}