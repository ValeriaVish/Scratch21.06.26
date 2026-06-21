/**
 * @description Pension-specific snapshot builder
 * Handles Pension-specific fields like deposits, accumulation, management fees.
 *
 * NOTE(snapshot-purity): This builder still reads directly from Life_Policy__c via
 * queryPolicyWithDetails(). The Gemel/Hishtalmut builders adopted a pure-snapshot
 * pattern (all SF reads migrated upstream to PoliciesController.getCalculationFormData,
 * builder sources exclusively from Operation__c.*_Json__c maps). See plan:
 * .cursor/plans/gemel-hishtalmut-forms-snapshot_9e6d120b.plan.md (§0, §1 Tier B).
 *
 * Each in-builder SF read is tagged inline with TODO(snapshot-purity) so the
 * migration targets are visible next to the code to change.
 */
public without sharing class FormsPensionSnapshotBuilder extends FormsBaseSnapshotBuilder {
    public override Integer getPolicyPresetId() {
        return FormsEnumMapper.POLICY_PRESET_PENSION; // 5
    }

    public override Integer getPlanType() {
        return FormsEnumMapper.PLAN_TYPE_PENSION; // 1
    }

    /**
     * @description Build new Pension policy from calculator data
     */
    public override Map<String, Object> buildNewPolicySnapshot(
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        String operationType,
        Integer parentPolicyId
    ) {
        Map<String, Object> policy = new Map<String, Object>();

        // PolicyStatusId: new/replacement policy is always NEW (1) for CHANGE and TRANSFER.
        // TemporaryRisk: resolved from the original SF Policy_Status__c ('4' = Temporary Risk).
        // For NEW/ADD (no detectedChangeType): fall back to operationType-based mapping.
        Integer resolvedStatusId;
        Boolean resolvedTemporaryRisk = false;

        if (
            FormsEnumMapper.DETECTED_CHANGE.equals(this.detectedChangeType) &&
            this.existedPolicyForm != null
        ) {
            resolvedStatusId = FormsEnumMapper.POLICY_STATUS_NEW; // 1
            String originalSfStatus = FormsEnumMapper.toStringOrDefault(
                this.existedPolicyForm.get('PolicyStatus'),
                null
            );
            resolvedTemporaryRisk = FormsEnumMapper.isTemporaryRisk(
                originalSfStatus
            );
        } else if (
            FormsEnumMapper.DETECTED_TRANSFER.equals(this.detectedChangeType)
        ) {
            resolvedStatusId = FormsEnumMapper.POLICY_STATUS_NEW; // 1
        } else {
            resolvedStatusId = FormsEnumMapper.getPolicyStatusIdByOperationType(
                operationType
            );
        }

        policy.put('PolicyStatusId', resolvedStatusId);

        // Operation-specific fields
        // For NEW ('5'): Omit PolicyId, ParentPolicyId, PensionFundRoute, ReplacedPolicies, PoliciesExchanged
        // For CHANGE ('3') and TRANSFER ('2'): Include these fields
        if (
            operationType == FormsEnumMapper.OPERATION_CHANGE ||
            operationType == FormsEnumMapper.OPERATION_TRANSFER
        ) {
            // CHANGE / TRANSFER - new/replacement policy
            policy.put('PolicyId', idGenerator.nextPolicyId());
            policy.put('ParentPolicyId', 0);
            policy.put('ReplacedPolicies', new List<Integer>());
            policy.put('PoliciesExchanged', new List<Integer>());
            // PensionFundRoute: OMIT if null (API requirement)
            Integer pensionFundRoute = getPensionFundRoute(newPolicyForm);
            if (pensionFundRoute != null) {
                policy.put('PensionFundRoute', pensionFundRoute);
            }
        }
        // For NEW: Don't add PolicyId, ParentPolicyId, PensionFundRoute

        policy.put('PersonId', null); // Will be set by service after client snapshot is built

        // Basic fields
        policy.put('ProducerId', resolveProducerId());
        policy.put('PlanType', getPlanType());
        policy.put(
            'AccountNumber',
            FormsEnumMapper.toStringOrDefault(
                newPolicyForm.get('policyNumber'),
                '0'
            )
        );

        // StartDate: Always include with validation
        String joinDate = (String) newPolicyForm.get('JoinDate');
        if (String.isNotBlank(joinDate)) {
            String formattedDate = FormsEnumMapper.convertDateFormat(joinDate);
            if (String.isNotBlank(formattedDate)) {
                policy.put('StartDate', formattedDate);
            } else {
                throw new FormsException('Invalid date format for JoinDate');
            }
        } else {
            // JoinDate is blank
            if (operationType == FormsEnumMapper.OPERATION_NEW) {
                // NEW operation - default to TODAY
                policy.put('StartDate', FormsEnumMapper.formatTodayISO());
            } else {
                // Non-NEW operation - StartDate is required
                throw new FormsException(
                    'StartDate is required for this operation type'
                );
            }
        }

        // PolicyPresetId: from existingPolicy in CHANGE ops, hardcoded for NEW ops
        // TODO(snapshot-purity): migrate to existedPolicyForm.get('PolicyPresetId') once
        // getCalculationFormData's pension branch populates this Tier B key. See plan
        // .cursor/plans/gemel-hishtalmut-forms-snapshot_9e6d120b.plan.md §1 Tier B.
        Integer resolvedPresetId;
        if (this.existingPolicy != null) {
            resolvedPresetId = FormsEnumMapper.toIntegerOrDefault(
                this.existingPolicy.twoTeamAPI_PolicyPresetId__c,
                0
            );
        } else {
            resolvedPresetId = getPolicyPresetId(); // hardcoded 5
        }
        if (resolvedPresetId == 0) {
            throw new FormsException(
                'PolicyPresetId could not be resolved: the Life Policy record type is not mapped to a 2Team preset. ' +
                'Please ensure twoTeamAPI_PolicyPresetId__c returns a non-zero value for this policy.'
            );
        }
        policy.put('PolicyPresetId', resolvedPresetId);

        policy.put('BaseSalary', 0.0);
        policy.put('AdditionalSalary', 0.0);
        policy.put('OtherSalary', 0.0);
        policy.put('AdditionalSalaryOption', 0);
        policy.put('OtherSalaryOption', 0);

        // InsuredSalary: Always include with default
        policy.put(
            'InsuredSalary',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults.get('insuredSalary'),
                0.0
            )
        );

        policy.put(
            'RetirementAge',
            FormsEnumMapper.toIntegerOrDefault(
                newPolicyForm.get('RetireAge'),
                0
            )
        );

        // --- Pension-specific fields ---

        // FreeLancerAllocationPercentage - hardcoded 16% per business rules
        policy.put('FreeLancerAllocationPercentage', 0.16);

        // TemporaryRisk: true only when original SF Policy_Status__c == '4' (Temporary Risk)
        // and a CHANGE operation is in progress. Resolved alongside PolicyStatusId above.
        policy.put('TemporaryRisk', resolvedTemporaryRisk);

        // AgentNumber - from existingPolicy (CHANGE) or "0" (NEW)
        if (this.existingPolicy != null) {
            policy.put(
                'AgentNumber',
                this.existingPolicy.Agent_Number__r
                        ?.Agent_Number_in_the_Insure__c != null
                    ? String.valueOf(
                          this.existingPolicy.Agent_Number__r.Agent_Number_in_the_Insure__c
                      )
                    : '0'
            );
        } else {
            policy.put('AgentNumber', '0');
        }

        // CombinedCapitalPercentage - hardcoded 0
        policy.put('CombinedCapitalPercentage', 0);

        policy.put(
            'BalanceForPension',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('BalanceForPension'),
                0.0
            )
        );

        // BrutoInterestRate - always from newPolicyForm
        policy.put(
            'BrutoInterestRate',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('RateYield'),
                0.0
            )
        );

        // CompensationAllocationPercentage - always from newPolicyForm
        policy.put(
            'CompensationAllocationPercentage',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('CompensationAllocationPercentage'),
                0.0
            )
        );

        policy.put(
            'EmployerAllocationPercentage',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('EmployerAllocationPercentage'),
                0.0
            )
        );

        policy.put(
            'EmployeeAllocationPercentage',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('EmployeeAllocationPercentage'),
                0.0
            )
        );

        // ManagementFeeOfMonthlyAmount - always from newPolicyForm (both ops)
        policy.put(
            'ManagementFeeOfMonthlyAmount',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('ManagementFeeOfMonthlyAmount'),
                0.0
            )
        );

        policy.put(
            'ManagementFeeOfAccumulatedAmount',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('ManagementFeeOfAccumulatedAmount'),
                0.0
            )
        );

        // Coverage fields - always include with defaults
        policy.put(
            'PensionEndInsuranceAge',
            FormsEnumMapper.toIntegerOrDefault(
                newPolicyForm.get('PensionEndInsuranceAgeWcf'),
                0
            )
        );

        // PensionAllowanceRelatives - from calculatorResults (both ops)
        policy.put(
            'PensionAllowanceRelatives',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults.get('pensionForRelatives'),
                0.0
            )
        );

        // PensionAllowanceSpouse - from calculatorResults (both ops)
        policy.put(
            'PensionAllowanceSpouse',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults.get('pensionForAlmana'),
                0.0
            )
        );

        // PensionAllowanceChildren - from calculatorResults (both ops)
        policy.put(
            'PensionAllowanceChildren',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults.get('pensionForOrphan'),
                0.0
            )
        );

        // PensionFactor - from calculatorResults (both ops)
        policy.put(
            'PensionFactor',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults.get('hCoff'),
                0.0
            )
        );

        // FutureValue - from calculatorResults (both ops)
        policy.put(
            'FutureValue',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults.get('totalPidion'),
                0.0
            )
        );

        // FundStatus: from Employment_Status__c, fallback to form SalaryCode
        policy.put(
            'FundStatus',
            resolveFundStatus(
                getEmploymentStatus(),
                newPolicyForm.get('SalaryCode')
            )
        );

        // TODO: m_pensionFundId is temporarily hardcoded to 1.
        // This is a workaround pending a fix from the 2Team API team.
        // Once resolved, this should be derived dynamically.
        policy.put('m_pensionFundId', 1);

        // Risk fields (not applicable for Pension) - OMIT entirely (don't add null values)

        // InvestmentPathId + MixPlans: mutually exclusive per 2Team API contract.
        // InvestmentPathId > 0 => single investment route (omit MixPlans).
        // InvestmentPathId == 0 => multiple/no routes (populate MixPlans instead).
        Integer investmentPathId = FormsEnumMapper.toIntegerOrDefault(
            newPolicyForm.get('InvestmentPathId'),
            0
        );
        policy.put('InvestmentPathId', investmentPathId);

        if (investmentPathId == 0) {
            Object mixPlansRaw = newPolicyForm.get('MixPlans');
            if (mixPlansRaw != null && mixPlansRaw instanceof List<Object>) {
                Integer policyIdForMix = policy.containsKey('PolicyId')
                    ? (Integer) policy.get('PolicyId')
                    : 0;
                List<Map<String, Object>> mixPlans = new List<Map<String, Object>>();
                for (Object item : (List<Object>) mixPlansRaw) {
                    Map<String, Object> entry = (Map<String, Object>) JSON.deserializeUntyped(
                        JSON.serialize(item)
                    );
                    entry.put('PolicyId', policyIdForMix);
                    mixPlans.add(entry);
                }
                policy.put('MixPlans', mixPlans);
            }
        }

        return policy;
    }

    /**
     * @description Build current Pension policy from SF data
     */
    public override Map<String, Object> buildCurrentPolicySnapshot(
        Id policyId
    ) {
        Life_Policy__c policy = queryPolicyWithDetails(policyId);
        // Store for use in buildNewPolicySnapshot (CHANGE operations)
        this.existingPolicy = policy;

        Map<String, Object> policyMap = new Map<String, Object>();
        Integer policyIdGenerated = idGenerator.getPolicyId(policy.Id);

        // Generated IDs and status
        policyMap.put('PolicyId', policyIdGenerated);
        policyMap.put('PersonId', 0);
        policyMap.put('ParentPolicyId', 0); // For CHANGE old policy, set to 0 (not null)
        policyMap.put('PolicyStatusId', resolveCurrentPolicyStatusId());

        // Basic fields
        policyMap.put(
            'ProducerId',
            Integer.valueOf(policy.Carrier__r.ProducerID_2TEAM__c)
        );
        policyMap.put('PlanType', getPlanType());
        // TODO(snapshot-purity): migrate to existedPolicyForm.get('policyNumber')
        // once getCalculationFormData populates this Tier B key for pension.
        policyMap.put(
            'AccountNumber',
            FormsEnumMapper.toStringOrDefault(policy.Policy_Number__c, '0')
        );
        policyMap.put('PolicyPresetId', getPolicyPresetId());
        // PensionFundRoute: from existedPolicyForm.InsuranceRoute (set by PoliciesController
        // via PensionFundIdentityParser). OMIT entirely if null (API requirement).
        Integer pensionFundRoute = getPensionFundRoute(this.existedPolicyForm);
        if (pensionFundRoute != null) {
            policyMap.put('PensionFundRoute', pensionFundRoute);
        }

        // StartDate - from Life_Policy__c.First_Joining_Date__c
        // TODO(snapshot-purity): migrate to existedPolicyForm.get('JoinDate') — already
        // populated by getCalculationFormData. Just swap the read and drop the SOQL field.
        if (policy.First_Joining_Date__c != null) {
            policyMap.put(
                'StartDate',
                FormsEnumMapper.formatDateISO(policy.First_Joining_Date__c)
            );
        } else {
            throw new FormsException(
                'StartDate is required: First Joining Date is missing on policy ' +
                policy.Policy_Number__c
            );
        }

        // PensionEndInsuranceAge - always include with default
        // TODO(snapshot-purity): migrate to existedPolicyForm.get('PensionEndInsuranceAgeWcf')
        // once getCalculationFormData's pension branch populates it (Gemel/Hishtalmut already does).
        if (!policy.Policy_Coverages__r.isEmpty()) {
            policyMap.put(
                'PensionEndInsuranceAge',
                FormsEnumMapper.toIntegerOrDefault(
                    policy.Policy_Coverages__r[0]
                        .Old_Age_Pension_Retirement_Age__c,
                    0
                )
            );
        } else {
            policyMap.put('PensionEndInsuranceAge', 0);
        }

        policyMap.put('BaseSalary', 0.0);
        policyMap.put('AdditionalSalary', 0.0);
        policyMap.put('OtherSalary', 0.0);
        policyMap.put('AdditionalSalaryOption', 0);
        policyMap.put('OtherSalaryOption', 0);
        policyMap.put('InsuredSalary', getExistedFormDecimal('Salary'));
        // TODO(snapshot-purity): migrate to existedPolicyForm.get('RetireAge') — already populated.
        policyMap.put(
            'RetirementAge',
            FormsEnumMapper.toIntegerOrDefault(policy.Retirement_Age__c, 0)
        );

        // Pension-specific fields - always include with defaults
        // TODO(snapshot-purity): migrate to existedPolicyForm.get('BalanceForPension') — already populated.
        policyMap.put(
            'BalanceForPension',
            policy.Total_Accumulation__c != null
                ? policy.Total_Accumulation__c
                : 0.0
        );

        // Allocation percentages and management fees: use existedPolicyForm (populated by
        // PoliciesController.getCalculationFormData from Deposit__c records and rate fields).
        // The SF summary fields (Total_Management_Fee__c, Total_Employer_Deposit_Nat_Ins_Savings__c, etc.)
        // are absolute amounts or may be null, which does not match the 2Team API decimal-rate contract.
        policyMap.put(
            'ManagementFeeOfMonthlyAmount',
            getExistedFormDecimal('ManagementFeeOfMonthlyAmount')
        );
        policyMap.put(
            'ManagementFeeOfAccumulatedAmount',
            getExistedFormDecimal('ManagementFeeOfAccumulatedAmount')
        );
        policyMap.put(
            'EmployerAllocationPercentage',
            getExistedFormDecimal('EmployerAllocationPercentage')
        );
        policyMap.put(
            'EmployeeAllocationPercentage',
            getExistedFormDecimal('EmployeeAllocationPercentage')
        );
        policyMap.put(
            'CompensationAllocationPercentage',
            getExistedFormDecimal('CompensationAllocationPercentage')
        );

        // New Pension-only fields
        // TODO(snapshot-purity): migrate AgentNumber to existedPolicyForm.get('AgentNumber').
        policyMap.put(
            'AgentNumber',
            policy.Agent_Number__r?.Agent_Number_in_the_Insure__c != null
                ? String.valueOf(
                      policy.Agent_Number__r.Agent_Number_in_the_Insure__c
                  )
                : '0'
        );
        // TODO(snapshot-purity): migrate LifeInsuranceUserCost to a new Tier B key
        // (Policy_Premium / LifeInsuranceUserCost form key) once getCalculationFormData populates it.
        policyMap.put(
            'LifeInsuranceUserCost',
            policy.Premium__c != null ? policy.Premium__c : 0.0
        );
        // TODO(snapshot-purity): migrate MonthlyDeposit to existedPolicyForm.get('MonthlyDeposit')
        // — Gemel/Hishtalmut already sources from the form; pension should follow.
        policyMap.put(
            'MonthlyDeposit',
            policy.Deposit_Amount__c != null ? policy.Deposit_Amount__c : 0.0
        );
        // TODO(snapshot-purity): migrate PensionFactor to a new Tier B key once
        // getCalculationFormData's pension branch populates it from Policy_Factor__c.
        policyMap.put(
            'PensionFactor',
            policy.Policy_Factor__c != null ? policy.Policy_Factor__c : 0.0
        );
        // TODO(snapshot-purity): migrate PredictedAllowance to existedPolicyForm.get('PredictedAllowance')
        // — Gemel/Hishtalmut already do this. Pension should follow same pattern.
        policyMap.put(
            'PredictedAllowance',
            policy.Old_Age_Pension_Amount__c != null
                ? policy.Old_Age_Pension_Amount__c
                : 0.0
        );
        // TODO(snapshot-purity): migrate FundStatus input to existedPolicyForm.get('EmploymentStatus')
        // — Gemel/Hishtalmut already do this.
        policyMap.put(
            'FundStatus',
            resolveFundStatus(
                policy.Insured_Person__r?.Employment_Status__c,
                this.existedPolicyForm != null
                    ? this.existedPolicyForm.get('SalaryCode')
                    : null
            )
        );
        // TODO: m_pensionFundId is temporarily hardcoded to 1.
        // This is a workaround pending a fix from the 2Team API team.
        // Once resolved, this should be derived dynamically.
        policyMap.put('m_pensionFundId', 1);

        // Risk fields (not applicable for Pension) - OMIT entirely (don't add null values)

        // Old/closing policy: include empty arrays per 2Team API contract
        policyMap.put('ReplacedPolicies', new List<Integer>());
        policyMap.put('PoliciesExchanged', new List<Integer>());

        // InvestmentPathId + MixPlans: mutually exclusive per 2Team API contract.
        // InvestmentPathId > 0 => single investment route (omit MixPlans).
        // InvestmentPathId == 0 => multiple/no routes (populate MixPlans instead).
        if (this.existedPolicyForm != null) {
            Integer investmentPathId = FormsEnumMapper.toIntegerOrDefault(
                this.existedPolicyForm.get('InvestmentPathId'),
                0
            );
            policyMap.put('InvestmentPathId', investmentPathId);

            if (investmentPathId == 0) {
                Object mixPlansRaw = this.existedPolicyForm.get('MixPlans');
                if (
                    mixPlansRaw != null && mixPlansRaw instanceof List<Object>
                ) {
                    List<Map<String, Object>> mixPlans = new List<Map<String, Object>>();
                    for (Object item : (List<Object>) mixPlansRaw) {
                        Map<String, Object> entry = (Map<String, Object>) JSON.deserializeUntyped(
                            JSON.serialize(item)
                        );
                        entry.put('PolicyId', policyIdGenerated);
                        mixPlans.add(entry);
                    }
                    policyMap.put('MixPlans', mixPlans);
                }
            }
        }

        return policyMap;
    }

    /**
     * @description Resolve Employment_Status__c from existingPolicy or Contact query.
     * Used by buildNewPolicySnapshot (which may not have the policy queried yet for NEW ops).
     */
    private String getEmploymentStatus() {
        if (this.existingPolicy != null) {
            return this.existingPolicy.Insured_Person__r?.Employment_Status__c;
        }
        if (this.contactId != null) {
            List<Contact> contacts = [
                SELECT Employment_Status__c
                FROM Contact
                WHERE Id = :this.contactId
                LIMIT 1
            ];
            if (!contacts.isEmpty()) {
                return contacts[0].Employment_Status__c;
            }
        }
        return null;
    }

    /**
     * @description Map Employment_Status__c to FundStatus with SalaryCode fallback.
     * When the Contact has no Employment_Status__c populated, derive FundStatus
     * from the calculator form's SalaryCode ('0' = Employee → 0, '1' = Freelancer → 1).
     */
    private Integer resolveFundStatus(
        String employmentStatus,
        Object salaryCode
    ) {
        Integer mapped = FormsEnumMapper.mapFundStatus(employmentStatus);
        if (mapped != 9999) {
            return mapped;
        }
        if (salaryCode != null) {
            String code = String.valueOf(salaryCode);
            if (code == '0') {
                return 0; // Employee
            }
            if (code == '1') {
                return 1; // Freelancer
            }
        }
        return 9999;
    }

    /**
     * @description Query Pension policy with coverages and new fields
     */
    private Life_Policy__c queryPolicyWithDetails(Id policyId) {
        return [
            SELECT
                Id,
                Insured_Person__c,
                Insured_Person__r.Employment_Status__c,
                Policy_Number__c,
                First_Joining_Date__c,
                Insured_Salary__c,
                Retirement_Age__c,
                Total_Accumulation__c,
                Policy_Salary__c,
                Total_Management_Fee__c,
                Total_Management_Fee_Rate_from_Savings__c,
                // PolicyPresetId mapping
                twoTeamAPI_PolicyPresetId__c,
                // Other fields
                Agent_Number__c,
                Agent_Number__r.Agent_Number_in_the_Insure__c,
                Premium__c,
                Deposit_Amount__c,
                Policy_Factor__c,
                Old_Age_Pension_Amount__c,
                Fund_Type__c,
                Total_Employer_Deposit_Nat_Ins_Savings__c,
                Total_Employee_Deposit_Parent_Savings__c,
                // Carrier info
                Carrier__c,
                Carrier__r.ProducerID_2TEAM__c,
                // Secondary Insured (spouse) for RelatedPersons in client snapshot
                Secondary_Insured__c,
                Secondary_Insured__r.Id,
                Secondary_Insured__r.FirstName,
                Secondary_Insured__r.LastName,
                Secondary_Insured__r.National_ID__c,
                Secondary_Insured__r.Birthdate,
                Secondary_Insured__r.GenderIdentity,
                Secondary_Insured__r.MailingStreet,
                Secondary_Insured__r.MailingCity,
                Secondary_Insured__r.Phone,
                Secondary_Insured__r.MobilePhone,
                Secondary_Insured__r.Email,
                // Coverage subquery
                (
                    SELECT
                        Old_Age_Pension_Retirement_Age__c,
                        Base_Salary_Disability_Survivors_Cur__c
                    FROM Policy_Coverages__r
                    LIMIT 1
                )
            FROM Life_Policy__c
            WHERE Id = :policyId
            LIMIT 1
        ];
    }
}