/**
 * @description Risk-specific snapshot builder
 * Handles Risk-specific fields like MedicalSupplement, ProfessionalSupplement
 */
public without sharing class FormsRiskSnapshotBuilder extends FormsBaseSnapshotBuilder {
    public override Integer getPolicyPresetId() {
        return FormsEnumMapper.POLICY_PRESET_RISK; // 17
    }

    public override Integer getPlanType() {
        return FormsEnumMapper.PLAN_TYPE_RISK; // 1 — TODO: confirm with 2Team Risk example payload
    }

    /**
     * @description Build new Risk policy from calculator data
     */
    public override Map<String, Object> buildNewPolicySnapshot(
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        String operationType,
        Integer parentPolicyId
    ) {
        Map<String, Object> policy = new Map<String, Object>();

        // PolicyStatusId: NEW (1) for CHANGE and TRANSFER (new/replacement policy),
        // derived from operation type for all other cases (e.g. NEW/ADD).
        // Explicit checks for both CHANGE and TRANSFER guard against future changes
        // to getPolicyStatusIdByOperationType returning an unexpected value.
        Integer resolvedStatusId;
        if (FormsEnumMapper.DETECTED_CHANGE.equals(this.detectedChangeType)) {
            resolvedStatusId = FormsEnumMapper.POLICY_STATUS_NEW; // 1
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
        // For NEW ('5'): Omit PolicyId, ParentPolicyId, ReplacedPolicies, PoliciesExchanged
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
            // Note: PensionFundRoute is Pension-only, not applicable for Risk
        }
        // For NEW: Don't add PolicyId, ParentPolicyId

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
        Integer resolvedPresetId;
        if (this.existingPolicy != null) {
            resolvedPresetId = FormsEnumMapper.toIntegerOrDefault(
                this.existingPolicy.twoTeamAPI_PolicyPresetId__c,
                0
            );
        } else {
            resolvedPresetId = getPolicyPresetId(); // hardcoded 17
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

        // Pension fields (not applicable for Risk) - OMIT entirely (don't add null values)

        // Risk-specific fields: Always include with defaults
        policy.put(
            'MedicalSupplement',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('MedicalSupplement'),
                0.0
            )
        );

        policy.put(
            'ProfessionalSupplement',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('ProfessionalSupplement'),
                0.0
            )
        );

        return policy;
    }

    /**
     * @description Build current Risk policy from SF data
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
        policyMap.put(
            'AccountNumber',
            FormsEnumMapper.toStringOrDefault(policy.Policy_Number__c, '0')
        );
        policyMap.put('PolicyPresetId', getPolicyPresetId());
        // Note: PensionFundRoute is Pension-only, not applicable for Risk

        // StartDate - from Life_Policy__c.First_Joining_Date__c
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

        // Risk-specific coverage fields - always include with defaults
        if (!policy.Policy_Coverages__r.isEmpty()) {
            policyMap.put(
                'MedicalSupplement',
                policy.Policy_Coverages__r[0]
                        .Medical_Addition_In_Percentages_Per__c != null
                    ? policy.Policy_Coverages__r[0]
                          .Medical_Addition_In_Percentages_Per__c
                    : 0.0
            );

            policyMap.put(
                'ProfessionalSupplement',
                policy.Policy_Coverages__r[0]
                        .Professional_Addition_Rate_Per__c != null
                    ? policy.Policy_Coverages__r[0]
                          .Professional_Addition_Rate_Per__c
                    : 0.0
            );
        } else {
            // Coverage fields default to 0.0 if no coverage exists
            policyMap.put('MedicalSupplement', 0.0);
            policyMap.put('ProfessionalSupplement', 0.0);
        }

        policyMap.put('BaseSalary', 0.0);
        policyMap.put('AdditionalSalary', 0.0);
        policyMap.put('OtherSalary', 0.0);
        policyMap.put('AdditionalSalaryOption', 0);
        policyMap.put('OtherSalaryOption', 0);
        policyMap.put('InsuredSalary', getExistedFormDecimal('Salary'));
        policyMap.put(
            'RetirementAge',
            FormsEnumMapper.toIntegerOrDefault(policy.Retirement_Age__c, 0)
        );

        // New shared fields (also used in Pension)
        policyMap.put(
            'AgentNumber',
            policy.Agent_Number__r?.Agent_Number_in_the_Insure__c != null
                ? String.valueOf(
                      policy.Agent_Number__r.Agent_Number_in_the_Insure__c
                  )
                : '0'
        );
        policyMap.put(
            'LifeInsuranceUserCost',
            policy.Premium__c != null ? policy.Premium__c : 0.0
        );

        // Pension fields (not applicable for Risk) - OMIT entirely (don't add null values)

        // Old/closing policy: include empty arrays per 2Team API contract
        policyMap.put('ReplacedPolicies', new List<Integer>());
        policyMap.put('PoliciesExchanged', new List<Integer>());

        return policyMap;
    }

    /**
     * @description Query Risk policy with coverages and new fields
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
                Policy_Salary__c,
                // PolicyPresetId mapping
                twoTeamAPI_PolicyPresetId__c,
                // Other fields (shared with Pension)
                Agent_Number__c,
                Agent_Number__r.Agent_Number_in_the_Insure__c,
                Premium__c,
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
                // Coverage subquery (Risk-specific fields)
                (
                    SELECT
                        Medical_Addition_In_Percentages_Per__c,
                        Professional_Addition_Rate_Per__c,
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