/**
 * @description Unit tests for FormsEducationFundSnapshotBuilder.
 *
 * Critically asserts the pure-snapshot pattern (see gemel-hishtalmut-forms-snapshot plan §0):
 *   the builder MUST NOT issue any SOQL on Life_Policy__c. Enforced via
 *   Limits.getQueries() delta around each buildNewPolicySnapshot /
 *   buildCurrentPolicySnapshot call.
 */
@isTest
private class FormsHishtalmutSnapshotBuilderTest {
    // ─── Helpers ────────────────────────────────────────────────────────────

    private static Map<String, Object> hishtalmutNewForm(String vat) {
        return new Map<String, Object>{
            'VAT' => vat,
            'policyNumber' => 'HISHT-NEW-001',
            'JoinDate' => '15/03/2025',
            'RetireAge' => 67,
            'SalaryCode' => '1', // freelancer — triggers FreeLancerAllocationPercentage = 0.16
            'BalanceForCapital' => 30000.0,
            'EmployerAllocationPercentage' => 0.025,
            'EmployeeAllocationPercentage' => 0.025,
            'ManagementFeeOfAccumulatedAmount' => 0.005,
            'MonthlyDeposit' => 800.0,
            'OneTimeDeposit' => 0.0,
            'InvestmentPathId' => 0
        };
    }

    private static Map<String, Object> hishtalmutExistedForm(String vat) {
        return new Map<String, Object>{
            'VAT' => vat,
            'policyNumber' => 'HISHT-OLD-001',
            // ISO YYYY-MM-DD — what getCalculationFormData actually produces
            // (Apex Date primitive marshalled to LWC). DD/MM/YYYY would mask
            // the StartDate=null bug fixed in PFS-387.
            'JoinDate' => '2020-01-01',
            'RetireAge' => 67,
            'SalaryCode' => '1',
            'BalanceForCapital' => 25000.0,
            'EmployerAllocationPercentage' => 0.025,
            'EmployeeAllocationPercentage' => 0.025,
            'ManagementFeeOfAccumulatedAmount' => 0.005,
            // Tier B keys populated by getCalculationFormData
            'AgentNumber' => '456',
            'MonthlyDeposit' => 750.0,
            'EmploymentStatus' => 'Independent', // freelancer
            'PensionEndInsuranceAgeWcf' => 67,
            'PolicyPresetId' => 9,
            'PolicyStatus' => '1',
            'InvestmentPathId' => 0
        };
    }

    private static Map<String, Object> hishtalmutCalcResults() {
        return new Map<String, Object>{
            'insuredSalary' => 12000.0,
            'FutureValue' => 250000.0,
            'FutureCapitalValue' => 50000.0
        };
    }

    // ─── Pure-snapshot pattern — NO SOQL allowed ─────────────────────────────

    @isTest
    static void testBuildNewPolicySnapshot_IssuesZeroSoqlOnLifePolicy() {
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Independent'
        );
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = hishtalmutExistedForm(
            carrier.Vat_Number__c
        );
        builder.contactId = client.Id;

        Test.startTest();
        Integer queriesBefore = Limits.getQueries();
        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            hishtalmutNewForm(carrier.Vat_Number__c),
            hishtalmutCalcResults(),
            FormsEnumMapper.OPERATION_CHANGE,
            0
        );
        Integer queriesAfter = Limits.getQueries();
        Test.stopTest();

        System.assertEquals(
            0,
            queriesAfter - queriesBefore,
            'Builder must issue zero SOQL queries (pure-snapshot pattern). Found ' +
            (queriesAfter - queriesBefore)
        );
        System.assertNotEquals(null, snapshot);
    }

    @isTest
    static void testBuildCurrentPolicySnapshot_IssuesZeroSoql() {
        Account carrier = FormsTestDataFactory.createCarrier();
        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = hishtalmutExistedForm(
            carrier.Vat_Number__c
        );

        Test.startTest();
        Integer queriesBefore = Limits.getQueries();
        Map<String, Object> current = builder.buildCurrentPolicySnapshot(
            '001000000000000AAA'
        );
        Integer queriesAfter = Limits.getQueries();
        Test.stopTest();

        System.assertEquals(
            0,
            queriesAfter - queriesBefore,
            'buildCurrentPolicySnapshot must issue zero SOQL. Found ' +
            (queriesAfter - queriesBefore)
        );
        System.assertNotEquals(null, current);
    }

    // ─── Field presence — Hishtalmut-specific ────────────────────────────────

    @isTest
    static void testNewOp_HishtalmutOnlyFieldsPresent() {
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Independent'
        );
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = hishtalmutExistedForm(
            carrier.Vat_Number__c
        );
        builder.contactId = client.Id;

        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            hishtalmutNewForm(carrier.Vat_Number__c),
            hishtalmutCalcResults(),
            FormsEnumMapper.OPERATION_CHANGE,
            0
        );

        // Sheet 3 (Hishtalmut col G = 1) mandatory fields
        System.assert(
            snapshot.containsKey('FreeLancerAllocationPercentage'),
            'FreeLancerAllocationPercentage required for Hishtalmut'
        );
        System.assert(
            snapshot.containsKey('IsLegalBeneficiars'),
            'IsLegalBeneficiars required for Hishtalmut'
        );

        // Freelancer salary code → FreeLancerAllocationPercentage = 0.16
        System.assertEquals(
            0.16,
            (Decimal) snapshot.get('FreeLancerAllocationPercentage'),
            'Freelancer SalaryCode → FreeLancerAllocationPercentage 0.16'
        );
    }

    @isTest
    static void testNewOp_OmitsGemelOnlyFields() {
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Independent'
        );
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = hishtalmutExistedForm(
            carrier.Vat_Number__c
        );
        builder.contactId = client.Id;

        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            hishtalmutNewForm(carrier.Vat_Number__c),
            hishtalmutCalcResults(),
            FormsEnumMapper.OPERATION_CHANGE,
            0
        );

        // Sheet 3 col G blank (not needed for Hishtalmut) — these should NOT be present
        System.assert(
            !snapshot.containsKey('CompensationAllocationPercentage'),
            'CompensationAllocationPercentage is Gemel-only (Sheet 3 col G blank for Hishtalmut)'
        );
        System.assert(
            !snapshot.containsKey('BalanceForPension'),
            'BalanceForPension is Gemel-only (Hishtalmut has no pension plan)'
        );
        System.assert(
            !snapshot.containsKey('PredictedAllowance'),
            'PredictedAllowance is Gemel-only'
        );
        // FundsPercentageForRetirement — Hishtalmut only per sheet but OMIT in V1 (no SF source)
        System.assert(
            !snapshot.containsKey('FundsPercentageForRetirement'),
            'FundsPercentageForRetirement OMITTED in V1 — awaiting SF field + product decision'
        );
    }

    @isTest
    static void testNewOp_PolicyPresetIdHishtalmutFund() {
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Independent'
        );
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = hishtalmutExistedForm(
            carrier.Vat_Number__c
        );
        builder.contactId = client.Id;

        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            hishtalmutNewForm(carrier.Vat_Number__c),
            hishtalmutCalcResults(),
            FormsEnumMapper.OPERATION_CHANGE,
            0
        );

        // CHANGE op: resolved from existedPolicyForm.PolicyPresetId = 9 (HishtalmutFund)
        System.assertEquals(
            9,
            (Integer) snapshot.get('PolicyPresetId'),
            'PolicyPresetId = 9 (HishtalmutFund) from existedPolicyForm'
        );
        System.assertEquals(
            7,
            (Integer) snapshot.get('PlanType'),
            'Hishtalmut PlanType must be 7 (education fund)'
        );
    }

    @isTest
    static void testBuildCurrentPolicySnapshot_ThrowsWithoutExistedForm() {
        Account carrier = FormsTestDataFactory.createCarrier();
        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = null;

        Boolean thrown = false;
        try {
            builder.buildCurrentPolicySnapshot('001000000000000AAA');
        } catch (FormsException e) {
            thrown = true;
            System.assert(
                e.getMessage().contains('pure-snapshot'),
                'Exception should mention pure-snapshot principle'
            );
        }
        System.assert(
            thrown,
            'buildCurrentPolicySnapshot must throw without existedPolicyForm'
        );
    }

    // ─── StartDate round-trip (PFS-387) ─────────────────────────────────────

    @isTest
    static void testBuildCurrentPolicySnapshot_StartDateFromIsoJoinDate() {
        Account carrier = FormsTestDataFactory.createCarrier();
        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = hishtalmutExistedForm(
            carrier.Vat_Number__c
        );

        Map<String, Object> current = builder.buildCurrentPolicySnapshot(
            '001000000000000AAA'
        );

        System.assertEquals(
            '2020-01-01T00:00:00+02:00',
            current.get('StartDate'),
            'YYYY-MM-DD existed JoinDate must convert to ISO StartDate'
        );
    }

    @isTest
    static void testBuildCurrentPolicySnapshot_ThrowsOnInvalidJoinDateFormat() {
        Account carrier = FormsTestDataFactory.createCarrier();
        FormsEducationFundSnapshotBuilder builder = new FormsEducationFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        Map<String, Object> existed = hishtalmutExistedForm(
            carrier.Vat_Number__c
        );
        existed.put('JoinDate', '20200101'); // unrecognised format
        builder.existedPolicyForm = existed;

        Boolean thrown = false;
        try {
            builder.buildCurrentPolicySnapshot('001000000000000AAA');
        } catch (FormsException e) {
            thrown = true;
            System.assert(
                e.getMessage().contains('Invalid date format'),
                'Exception must name the format problem: ' + e.getMessage()
            );
        }
        System.assert(
            thrown,
            'buildCurrentPolicySnapshot must throw on invalid JoinDate format'
        );
    }
}