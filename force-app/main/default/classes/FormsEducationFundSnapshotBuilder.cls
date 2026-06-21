/**
 * @description Education Fund / Hishtalmut (קרן השתלמות) snapshot builder — PURE JSON TRANSFORMER.
 *
 * Design principle (see gemel-hishtalmut-forms-snapshot plan §0):
 *   Builder does ZERO SOQL on Life_Policy__c. Every field sources from:
 *     - newPolicyForm (agent's edited form)
 *     - existedPolicyForm (pre-edit snapshot from getCalculationFormData)
 *     - calculatorResults (2Team engine output)
 *   All SF field reads were migrated upstream to PoliciesController.getCalculationFormData
 *   (Tier B form keys, see plan §1 Tier B).
 *
 * Field selection driven by Sheet 3 "Forms - Policy" קרן השתלמות column (1 = needed).
 *
 * Hishtalmut-only fields (not in Gemel):
 *   FreeLancerAllocationPercentage (Sheet 3 row 2), IsLegalBeneficiars (row 3),
 *   FundsPercentageForRetirement (row 24 — OMIT V1, no SF source)
 *
 * Hishtalmut OMITS (sent by Gemel but not Hishtalmut):
 *   CompensationAllocationPercentage (Sheet 3 col G blank, col H = 1)
 *   BalanceForPension (Gemel only — Hishtalmut has no pension plan), PredictedAllowance
 */
public without sharing class FormsEducationFundSnapshotBuilder extends FormsBaseSnapshotBuilder {
    public override Integer getPolicyPresetId() {
        return FormsEnumMapper.POLICY_PRESET_EDUCATION_FUND;
    }

    public override Integer getPlanType() {
        return FormsEnumMapper.PLAN_TYPE_EDUCATION_FUND; // 7 (Hishtalmut)
    }

    public override Map<String, Object> buildNewPolicySnapshot(
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        String operationType,
        Integer parentPolicyId
    ) {
        Map<String, Object> policy = new Map<String, Object>();

        // PolicyStatusId
        Integer resolvedStatusId;
        if (
            FormsEnumMapper.DETECTED_CHANGE.equals(this.detectedChangeType) &&
            this.existedPolicyForm != null
        ) {
            resolvedStatusId = FormsEnumMapper.POLICY_STATUS_NEW;
        } else if (
            FormsEnumMapper.DETECTED_TRANSFER.equals(this.detectedChangeType)
        ) {
            resolvedStatusId = FormsEnumMapper.POLICY_STATUS_NEW;
        } else {
            resolvedStatusId = FormsEnumMapper.getPolicyStatusIdByOperationType(
                operationType
            );
        }
        policy.put('PolicyStatusId', resolvedStatusId);

        if (
            operationType == FormsEnumMapper.OPERATION_CHANGE ||
            operationType == FormsEnumMapper.OPERATION_TRANSFER
        ) {
            policy.put('PolicyId', idGenerator.nextPolicyId());
            policy.put('ParentPolicyId', 0);
            policy.put('ReplacedPolicies', new List<Integer>());
            policy.put('PoliciesExchanged', new List<Integer>());
        }

        policy.put('PersonId', null);
        policy.put('ProducerId', resolveProducerId());
        policy.put('PlanType', getPlanType());

        policy.put(
            'AccountNumber',
            FormsEnumMapper.toStringOrDefault(
                newPolicyForm.get('policyNumber'),
                '0'
            )
        );

        String joinDate = (String) newPolicyForm.get('JoinDate');
        if (String.isNotBlank(joinDate)) {
            String formattedDate = FormsEnumMapper.convertDateFormat(joinDate);
            if (String.isNotBlank(formattedDate)) {
                policy.put('StartDate', formattedDate);
            } else {
                throw new FormsException('Invalid date format for JoinDate');
            }
        } else if (operationType == FormsEnumMapper.OPERATION_NEW) {
            policy.put('StartDate', FormsEnumMapper.formatTodayISO());
        } else {
            throw new FormsException(
                'StartDate is required for this operation type'
            );
        }

        Integer resolvedPresetId = getExistedFormInteger('PolicyPresetId', 0);
        if (resolvedPresetId == 0) {
            resolvedPresetId = getPolicyPresetId();
        }
        policy.put('PolicyPresetId', resolvedPresetId);

        policy.put('BaseSalary', 0.0);
        policy.put('AdditionalSalary', 0.0);
        policy.put('OtherSalary', 0.0);
        policy.put('AdditionalSalaryOption', 0);
        policy.put('OtherSalaryOption', 0);

        policy.put(
            'InsuredSalary',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults?.get('insuredSalary'),
                0.0
            )
        );

        policy.put(
            'RetirementAge',
            FormsEnumMapper.toIntegerOrDefault(
                newPolicyForm.get('RetireAge'),
                67
            )
        );

        policy.put(
            'AgentNumber',
            FormsEnumMapper.toStringOrDefault(
                this.existedPolicyForm != null
                    ? this.existedPolicyForm.get('AgentNumber')
                    : null,
                '0'
            )
        );

        // ── Hishtalmut-only fields ──────────────────────────────────────────

        // FreeLancerAllocationPercentage — Hishtalmut only, Sheet 3 row 2
        // Derive from SalaryCode: 16% default for freelancers, 0 for salaried.
        Integer salaryCode = FormsEnumMapper.toIntegerOrDefault(
            newPolicyForm.get('SalaryCode'),
            0
        );
        policy.put(
            'FreeLancerAllocationPercentage',
            salaryCode == 1 ? 0.16 : 0.0
        );

        // IsLegalBeneficiars — Sheet 3 row 3, Hishtalmut only.
        // TODO(forms-gap): derive from newPolicyForm once LWC adds the checkbox field.
        // Emits false by the "empty" convention (see fillFormsHandler reference payload).
        policy.put(
            'IsLegalBeneficiars',
            newPolicyForm.get('IsLegalBeneficiars') == true
        );

        // FundsPercentageForRetirement — Sheet 3 row 24, Hishtalmut only. OMIT in V1 (no SF source).
        // TODO(forms-gap): add once product defines SF field.

        // CombinedCapitalPercentage / CombinedAllowancePercentage (derived)
        policy.put('CombinedCapitalPercentage', 0);
        policy.put('CombinedAllowancePercentage', 1);

        // BalanceForCapital — shared with Gemel (Sheet 3 row 13)
        policy.put(
            'BalanceForCapital',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('BalanceForCapital'),
                0.0
            )
        );

        // CompensationAllocationPercentage — NOT SENT for Hishtalmut (Sheet 3 col G blank).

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

        policy.put(
            'ManagementFeeOfAccumulatedAmount',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('ManagementFeeOfAccumulatedAmount'),
                0.0
            )
        );

        // MonthlyDeposit — prefer form, fall back to existed (Tier B key)
        Decimal monthlyDeposit = FormsEnumMapper.toDecimalOrDefault(
            newPolicyForm.get('MonthlyDeposit'),
            getExistedFormDecimal('MonthlyDeposit')
        );
        policy.put('MonthlyDeposit', monthlyDeposit);

        // FutureValue / FutureCapitalValue — from calculator results
        policy.put(
            'FutureValue',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults?.get('FutureValue'),
                0.0
            )
        );
        policy.put(
            'FutureCapitalValue',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults?.get('FutureCapitalValue'),
                0.0
            )
        );

        // PensionEndInsuranceAge
        Integer endInsuranceAge = FormsEnumMapper.toIntegerOrDefault(
            newPolicyForm.get('RetireAge'),
            getExistedFormInteger('PensionEndInsuranceAgeWcf', 67)
        );
        policy.put('PensionEndInsuranceAge', endInsuranceAge);

        // FundStatus
        policy.put(
            'FundStatus',
            resolveFundStatus(
                this.existedPolicyForm != null
                    ? (String) this.existedPolicyForm.get('EmploymentStatus')
                    : null,
                newPolicyForm.get('SalaryCode')
            )
        );

        // OneTimeDeposit — LWC field (Tier C). TODO: product to define SF field for CUR side.
        policy.put(
            'OneTimeDeposit',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('OneTimeDeposit'),
                0.0
            )
        );

        // InvestmentPathId + MixPlans (mutually exclusive)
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
     * @description PURE JSON TRANSFORMER — sources from existedPolicyForm only.
     */
    public override Map<String, Object> buildCurrentPolicySnapshot(
        Id policyId
    ) {
        if (this.existedPolicyForm == null) {
            throw new FormsException(
                'buildCurrentPolicySnapshot: existedPolicyForm is required for Education_Fund ' +
                '(pure-snapshot pattern — no SOQL fallback)'
            );
        }

        Map<String, Object> current = new Map<String, Object>();
        current.put('PolicyId', idGenerator.nextPolicyId());
        current.put('PolicyStatusId', resolveCurrentPolicyStatusId());
        current.put('ProducerId', resolveProducerId());
        current.put('PlanType', getPlanType());

        current.put(
            'AccountNumber',
            FormsEnumMapper.toStringOrDefault(
                this.existedPolicyForm.get('policyNumber'),
                '0'
            )
        );

        String existedJoinDate = FormsEnumMapper.toStringOrDefault(
            this.existedPolicyForm.get('JoinDate'),
            null
        );
        if (String.isNotBlank(existedJoinDate)) {
            String formattedDate = FormsEnumMapper.convertDateFormat(
                existedJoinDate
            );
            if (String.isNotBlank(formattedDate)) {
                current.put('StartDate', formattedDate);
            } else {
                throw new FormsException(
                    'Invalid date format for existed JoinDate: ' +
                    existedJoinDate
                );
            }
        }

        Integer currentPresetId = getExistedFormInteger('PolicyPresetId', 0);
        if (currentPresetId == 0) {
            currentPresetId = getPolicyPresetId();
        }
        current.put('PolicyPresetId', currentPresetId);

        current.put(
            'RetirementAge',
            FormsEnumMapper.toIntegerOrDefault(
                this.existedPolicyForm.get('RetireAge'),
                67
            )
        );

        current.put(
            'AgentNumber',
            FormsEnumMapper.toStringOrDefault(
                this.existedPolicyForm.get('AgentNumber'),
                '0'
            )
        );

        current.put(
            'EmployerAllocationPercentage',
            getExistedFormDecimal('EmployerAllocationPercentage')
        );
        current.put(
            'EmployeeAllocationPercentage',
            getExistedFormDecimal('EmployeeAllocationPercentage')
        );
        current.put(
            'ManagementFeeOfAccumulatedAmount',
            getExistedFormDecimal('ManagementFeeOfAccumulatedAmount')
        );
        current.put(
            'BalanceForCapital',
            getExistedFormDecimal('BalanceForCapital')
        );
        current.put('MonthlyDeposit', getExistedFormDecimal('MonthlyDeposit'));

        current.put(
            'PensionEndInsuranceAge',
            getExistedFormInteger('PensionEndInsuranceAgeWcf', 67)
        );

        current.put(
            'FundStatus',
            resolveFundStatus(
                (String) this.existedPolicyForm.get('EmploymentStatus'),
                this.existedPolicyForm.get('SalaryCode')
            )
        );

        Integer existedInvestmentPathId = FormsEnumMapper.toIntegerOrDefault(
            this.existedPolicyForm.get('InvestmentPathId'),
            0
        );
        current.put('InvestmentPathId', existedInvestmentPathId);
        if (existedInvestmentPathId == 0) {
            Object existedMixPlansRaw = this.existedPolicyForm.get('MixPlans');
            if (
                existedMixPlansRaw != null &&
                existedMixPlansRaw instanceof List<Object>
            ) {
                Integer curPolicyId = (Integer) current.get('PolicyId');
                List<Map<String, Object>> mixPlans = new List<Map<String, Object>>();
                for (Object item : (List<Object>) existedMixPlansRaw) {
                    Map<String, Object> entry = (Map<String, Object>) JSON.deserializeUntyped(
                        JSON.serialize(item)
                    );
                    entry.put('PolicyId', curPolicyId);
                    mixPlans.add(entry);
                }
                current.put('MixPlans', mixPlans);
            }
        }

        return current;
    }

    // ── Pure helpers (no SOQL) ────────────────────────────────────────────────

    private Integer getExistedFormInteger(String key, Integer defaultValue) {
        if (this.existedPolicyForm == null)
            return defaultValue;
        return FormsEnumMapper.toIntegerOrDefault(
            this.existedPolicyForm.get(key),
            defaultValue
        );
    }

    private Integer resolveFundStatus(
        String employmentStatus,
        Object salaryCodeRaw
    ) {
        if (String.isNotBlank(employmentStatus)) {
            Integer mapped = FormsEnumMapper.mapFundStatus(employmentStatus);
            if (mapped != null)
                return mapped;
        }
        Integer salaryCode = FormsEnumMapper.toIntegerOrDefault(
            salaryCodeRaw,
            0
        );
        return salaryCode == 1 ? 1 : 0;
    }
}