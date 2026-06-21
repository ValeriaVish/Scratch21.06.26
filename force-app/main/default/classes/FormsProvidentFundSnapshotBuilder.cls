/**
 * @description Provident Fund (גמל) snapshot builder — PURE JSON TRANSFORMER.
 * Handles Provident_Funds and Investment_Provident_Fund record types.
 *
 * Design principle (see gemel-hishtalmut-forms-snapshot plan §0):
 *   Builder does ZERO SOQL on Life_Policy__c. Every field sources from one of:
 *     - newPolicyForm (agent's edited form)
 *     - existedPolicyForm (pre-edit snapshot from getCalculationFormData)
 *     - calculatorResults (2Team engine output)
 *   All SF field reads were migrated upstream to PoliciesController.getCalculationFormData
 *   (Tier B form keys, see plan §1 Tier B).
 *
 * Field selection driven by Sheet 3 "Forms - Policy" קופת גמל column (1 = needed).
 */
public without sharing class FormsProvidentFundSnapshotBuilder extends FormsBaseSnapshotBuilder {
    public override Integer getPolicyPresetId() {
        return FormsEnumMapper.POLICY_PRESET_PROVIDENT_FUND;
    }

    public override Integer getPlanType() {
        return FormsEnumMapper.PLAN_TYPE_PROVIDENT_FUND; // 8 (Gemel)
    }

    public override Map<String, Object> buildNewPolicySnapshot(
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        String operationType,
        Integer parentPolicyId
    ) {
        Map<String, Object> policy = new Map<String, Object>();

        // PolicyStatusId resolution (NEW/ADD vs CHANGE vs TRANSFER)
        Integer resolvedStatusId;
        Boolean resolvedTemporaryRisk = false;
        if (
            FormsEnumMapper.DETECTED_CHANGE.equals(this.detectedChangeType) &&
            this.existedPolicyForm != null
        ) {
            resolvedStatusId = FormsEnumMapper.POLICY_STATUS_NEW;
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

        // AccountNumber — from newPolicyForm.policyNumber (pure form read)
        policy.put(
            'AccountNumber',
            FormsEnumMapper.toStringOrDefault(
                newPolicyForm.get('policyNumber'),
                '0'
            )
        );

        // StartDate — from newPolicyForm.JoinDate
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

        // PolicyPresetId — from existedPolicyForm (Tier B key) for CHANGE, fallback to hardcoded GemelFund for NEW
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

        // InsuredSalary — from calculator results (pension pattern)
        policy.put(
            'InsuredSalary',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults?.get('insuredSalary'),
                0.0
            )
        );

        // RetirementAge — from newPolicyForm
        policy.put(
            'RetirementAge',
            FormsEnumMapper.toIntegerOrDefault(
                newPolicyForm.get('RetireAge'),
                67
            )
        );

        // AgentNumber — from existedPolicyForm (Tier B key, populated by getCalculationFormData)
        policy.put(
            'AgentNumber',
            FormsEnumMapper.toStringOrDefault(
                this.existedPolicyForm != null
                    ? this.existedPolicyForm.get('AgentNumber')
                    : null,
                '0'
            )
        );

        // CombinedCapitalPercentage — hardcoded 0 (Sheet 3 derived field, no SF source)
        policy.put('CombinedCapitalPercentage', 0);

        // CombinedAllowancePercentage — derived: 1 - CombinedCapitalPercentage
        policy.put('CombinedAllowancePercentage', 1);

        // BalanceForCapital — from newPolicyForm (Tier C: user-editable)
        policy.put(
            'BalanceForCapital',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('BalanceForCapital'),
                0.0
            )
        );

        // BalanceForPension — Gemel-only field (Sheet 3 row 14 — מנהלים + גמל)
        policy.put(
            'BalanceForPension',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('BalanceForPension'),
                0.0
            )
        );

        // CompensationAllocationPercentage — Gemel only (Sheet 3 col H = 1, col G = blank)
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

        policy.put(
            'ManagementFeeOfAccumulatedAmount',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('ManagementFeeOfAccumulatedAmount'),
                0.0
            )
        );

        // MonthlyDeposit — Sheet 3 row 21, mandatory. Prefer form (user may override),
        // fall back to existed (Tier B key populated from Life_Policy__c.Deposit_Amount__c)
        Decimal monthlyDeposit = FormsEnumMapper.toDecimalOrDefault(
            newPolicyForm.get('MonthlyDeposit'),
            getExistedFormDecimal('MonthlyDeposit')
        );
        policy.put('MonthlyDeposit', monthlyDeposit);

        // FutureValue — from calculator results (Sheet 3 row 25)
        policy.put(
            'FutureValue',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults?.get('FutureValue'),
                0.0
            )
        );

        // FutureCapitalValue — from calculator results (Sheet 3 row 26)
        policy.put(
            'FutureCapitalValue',
            FormsEnumMapper.toDecimalOrDefault(
                calculatorResults?.get('FutureCapitalValue'),
                0.0
            )
        );

        // PredictedAllowance (קצבה צפויה) — Gemel only, Sheet 3 row 27.
        // Prefer calc result; fall back to existed (Tier B key from Old_Age_Pension_Amount__c)
        Decimal predictedAllowance = FormsEnumMapper.toDecimalOrDefault(
            calculatorResults?.get('PensionForZikna'),
            getExistedFormDecimal('PredictedAllowance')
        );
        policy.put('PredictedAllowance', predictedAllowance);

        // PensionEndInsuranceAge — Sheet 3 row 30. Prefer form (RetireAge), fall back to existed (Tier B key)
        Integer endInsuranceAge = FormsEnumMapper.toIntegerOrDefault(
            newPolicyForm.get('RetireAge'),
            getExistedFormInteger('PensionEndInsuranceAgeWcf', 67)
        );
        policy.put('PensionEndInsuranceAge', endInsuranceAge);

        // FundStatus — from existedPolicyForm.EmploymentStatus (Tier B key), fallback to form SalaryCode
        policy.put(
            'FundStatus',
            resolveFundStatus(
                this.existedPolicyForm != null
                    ? (String) this.existedPolicyForm.get('EmploymentStatus')
                    : null,
                newPolicyForm.get('SalaryCode')
            )
        );

        // OneTimeDeposit — Tier C, LWC field with no SF source (TODO: product to define SF field).
        policy.put(
            'OneTimeDeposit',
            FormsEnumMapper.toDecimalOrDefault(
                newPolicyForm.get('OneTimeDeposit'),
                0.0
            )
        );

        // InvestmentPathId + MixPlans (mutually exclusive — reuse pension pattern verbatim)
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

        // Tier D — OMIT (no SF source; TODO: product decision)
        // policy.put('IsLegalBeneficiars', ...);            // OMIT — Hishtalmut only anyway
        // policy.put('InspectorName', ...);                 // OMIT
        // policy.put('FundsPercentageForRetirement', ...);  // OMIT — Hishtalmut only

        return policy;
    }

    /**
     * @description Build current policy snapshot — PURE JSON TRANSFORMER.
     * Sources entirely from this.existedPolicyForm; does NOT query Life_Policy__c.
     */
    public override Map<String, Object> buildCurrentPolicySnapshot(
        Id policyId
    ) {
        if (this.existedPolicyForm == null) {
            throw new FormsException(
                'buildCurrentPolicySnapshot: existedPolicyForm is required for Provident_Funds ' +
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
            'CompensationAllocationPercentage',
            getExistedFormDecimal('CompensationAllocationPercentage')
        );
        current.put(
            'ManagementFeeOfAccumulatedAmount',
            getExistedFormDecimal('ManagementFeeOfAccumulatedAmount')
        );
        current.put(
            'BalanceForCapital',
            getExistedFormDecimal('BalanceForCapital')
        );
        current.put(
            'BalanceForPension',
            getExistedFormDecimal('BalanceForPension')
        );
        current.put('MonthlyDeposit', getExistedFormDecimal('MonthlyDeposit'));
        current.put(
            'PredictedAllowance',
            getExistedFormDecimal('PredictedAllowance')
        );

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

        // InvestmentPathId + MixPlans — same mutually-exclusive pattern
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

    /**
     * Reads an Integer from existedPolicyForm with a default.
     * Local helper to avoid ambiguous coercion when the map holds Decimals.
     */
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