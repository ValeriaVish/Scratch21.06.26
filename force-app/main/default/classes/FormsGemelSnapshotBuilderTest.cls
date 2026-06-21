/**
 * @description Unit tests for FormsProvidentFundSnapshotBuilder.
 *
 * Critically asserts the pure-snapshot pattern (see gemel-hishtalmut-forms-snapshot plan §0):
 *   the builder MUST NOT issue any SOQL on Life_Policy__c. This is enforced via
 *   a Limits.getQueries() delta around each buildNewPolicySnapshot /
 *   buildCurrentPolicySnapshot call.
 */
@isTest
private class FormsGemelSnapshotBuilderTest {
    // ─── Helpers ────────────────────────────────────────────────────────────

    /** New-policy form map — minimum required keys for a valid snapshot */
    private static Map<String, Object> gemelNewForm(String vat) {
        return new Map<String, Object>{
            'VAT' => vat,
            'policyNumber' => 'GEMEL-NEW-001',
            'JoinDate' => '15/03/2025',
            'RetireAge' => 67,
            'SalaryCode' => '0',
            'BalanceForCapital' => 10000.0,
            'BalanceForPension' => 50000.0,
            'CompensationAllocationPercentage' => 0.0833,
            'EmployerAllocationPercentage' => 0.065,
            'EmployeeAllocationPercentage' => 0.06,
            'ManagementFeeOfAccumulatedAmount' => 0.007,
            'MonthlyDeposit' => 1500.0,
            'OneTimeDeposit' => 0.0,
            'InvestmentPathId' => 0
        };
    }

    /** Existed-policy form — Tier B keys populated as getCalculationFormData would */
    private static Map<String, Object> gemelExistedForm(String vat) {
        return new Map<String, Object>{
            'VAT' => vat,
            'policyNumber' => 'GEMEL-OLD-001',
            // ISO YYYY-MM-DD — what getCalculationFormData actually produces
            // (Apex Date primitive marshalled to LWC). DD/MM/YYYY would mask
            // the StartDate=null bug fixed in PFS-387.
            'JoinDate' => '2020-01-01',
            'RetireAge' => 67,
            'SalaryCode' => '0',
            'BalanceForCapital' => 8000.0,
            'BalanceForPension' => 45000.0,
            'EmployerAllocationPercentage' => 0.065,
            'EmployeeAllocationPercentage' => 0.06,
            'CompensationAllocationPercentage' => 0.0833,
            'ManagementFeeOfAccumulatedAmount' => 0.007,
            // Tier B keys populated by getCalculationFormData's Gemel/Hishtalmut branch:
            'AgentNumber' => '123',
            'MonthlyDeposit' => 1400.0,
            'PredictedAllowance' => 3500.0,
            'EmploymentStatus' => 'Employee',
            'PensionEndInsuranceAgeWcf' => 67,
            'PolicyPresetId' => 10,
            'PolicyStatus' => '1',
            'InvestmentPathId' => 0
        };
    }

    private static Map<String, Object> gemelCalcResults() {
        return new Map<String, Object>{
            'insuredSalary' => 15000.0,
            'FutureValue' => 500000.0,
            'FutureCapitalValue' => 100000.0,
            'PensionForZikna' => 4200.0
        };
    }

    // ─── Pure-snapshot pattern — NO SOQL allowed ─────────────────────────────

    @isTest
    static void testBuildNewPolicySnapshot_IssuesZeroSoqlOnLifePolicy() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = gemelExistedForm(carrier.Vat_Number__c);
        builder.contactId = client.Id;

        Test.startTest();
        Integer queriesBefore = Limits.getQueries();
        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            gemelNewForm(carrier.Vat_Number__c),
            gemelCalcResults(),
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
        Life_Policy__c policy = new Life_Policy__c(Name = 'stub');

        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = gemelExistedForm(carrier.Vat_Number__c);

        // Skip actually inserting — pure builder never reads the SF record anyway.
        // Pass a dummy Id to satisfy the signature.
        Id fakeId = '001000000000000AAA';

        Test.startTest();
        Integer queriesBefore = Limits.getQueries();
        Map<String, Object> current = builder.buildCurrentPolicySnapshot(
            fakeId
        );
        Integer queriesAfter = Limits.getQueries();
        Test.stopTest();

        System.assertEquals(
            0,
            queriesAfter - queriesBefore,
            'buildCurrentPolicySnapshot must issue zero SOQL (pure-snapshot pattern). Found ' +
            (queriesAfter - queriesBefore)
        );
        System.assertNotEquals(null, current);
    }

    // ─── Field presence + values ────────────────────────────────────────────

    @isTest
    static void testNewOp_RequiredFieldsPresent() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = gemelExistedForm(carrier.Vat_Number__c);
        builder.contactId = client.Id;

        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            gemelNewForm(carrier.Vat_Number__c),
            gemelCalcResults(),
            FormsEnumMapper.OPERATION_CHANGE,
            0
        );

        // Sheet 3 (Gemel) mandatory fields
        System.assert(
            snapshot.containsKey('ProducerId'),
            'ProducerId required'
        );
        System.assert(snapshot.containsKey('PlanType'), 'PlanType required');
        System.assertEquals(
            8,
            (Integer) snapshot.get('PlanType'),
            'Gemel PlanType must be 8 (provident fund)'
        );
        System.assert(
            snapshot.containsKey('AccountNumber'),
            'AccountNumber required'
        );
        System.assert(snapshot.containsKey('StartDate'), 'StartDate required');
        System.assert(
            snapshot.containsKey('PolicyPresetId'),
            'PolicyPresetId required'
        );
        System.assert(
            snapshot.containsKey('RetirementAge'),
            'RetirementAge required'
        );
        System.assert(
            snapshot.containsKey('AgentNumber'),
            'AgentNumber required'
        );
        System.assert(
            snapshot.containsKey('BalanceForCapital'),
            'BalanceForCapital required'
        );
        System.assert(
            snapshot.containsKey('BalanceForPension'),
            'BalanceForPension required (Gemel)'
        );
        System.assert(
            snapshot.containsKey('CompensationAllocationPercentage'),
            'CompensationAllocationPercentage required (Gemel only)'
        );
        System.assert(
            snapshot.containsKey('EmployerAllocationPercentage'),
            'EmployerAllocationPercentage required'
        );
        System.assert(
            snapshot.containsKey('EmployeeAllocationPercentage'),
            'EmployeeAllocationPercentage required'
        );
        System.assert(
            snapshot.containsKey('ManagementFeeOfAccumulatedAmount'),
            'ManagementFeeOfAccumulatedAmount required'
        );
        System.assert(
            snapshot.containsKey('MonthlyDeposit'),
            'MonthlyDeposit required'
        );
        System.assert(
            snapshot.containsKey('FutureValue'),
            'FutureValue required'
        );
        System.assert(
            snapshot.containsKey('FutureCapitalValue'),
            'FutureCapitalValue required'
        );
        System.assert(
            snapshot.containsKey('PredictedAllowance'),
            'PredictedAllowance required (Gemel)'
        );
        System.assert(
            snapshot.containsKey('FundStatus'),
            'FundStatus required'
        );
        System.assert(
            snapshot.containsKey('InvestmentPathId'),
            'InvestmentPathId required'
        );

        // Hishtalmut-only fields should NOT be present on a Gemel snapshot
        System.assert(
            !snapshot.containsKey('FreeLancerAllocationPercentage'),
            'FreeLancerAllocationPercentage is Hishtalmut-only'
        );
        System.assert(
            !snapshot.containsKey('IsLegalBeneficiars'),
            'IsLegalBeneficiars is Hishtalmut-only'
        );
    }

    @isTest
    static void testNewOp_PolicyPresetIdGemelFund() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = gemelExistedForm(carrier.Vat_Number__c);
        builder.contactId = client.Id;

        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            gemelNewForm(carrier.Vat_Number__c),
            gemelCalcResults(),
            FormsEnumMapper.OPERATION_CHANGE,
            0
        );

        // CHANGE op: resolved from existedPolicyForm.PolicyPresetId = 10 (GemelFund)
        System.assertEquals(
            10,
            (Integer) snapshot.get('PolicyPresetId'),
            'PolicyPresetId = 10 (GemelFund) from existedPolicyForm'
        );
    }

    @isTest
    static void testNewOp_FundStatusFromExistedEmploymentStatus() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = gemelExistedForm(carrier.Vat_Number__c);
        builder.contactId = client.Id;

        Map<String, Object> snapshot = builder.buildNewPolicySnapshot(
            gemelNewForm(carrier.Vat_Number__c),
            gemelCalcResults(),
            FormsEnumMapper.OPERATION_CHANGE,
            0
        );

        // existedPolicyForm.EmploymentStatus = 'Employee' → FundStatus 0
        System.assertEquals(
            0,
            (Integer) snapshot.get('FundStatus'),
            'FundStatus = 0 (Employee) from existedPolicyForm.EmploymentStatus'
        );
    }

    @isTest
    static void testBuildCurrentPolicySnapshot_ThrowsWithoutExistedForm() {
        Account carrier = FormsTestDataFactory.createCarrier();
        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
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
        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        builder.existedPolicyForm = gemelExistedForm(carrier.Vat_Number__c);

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
        FormsProvidentFundSnapshotBuilder builder = new FormsProvidentFundSnapshotBuilder();
        builder.resolvedCarrier = carrier;
        Map<String, Object> existed = gemelExistedForm(carrier.Vat_Number__c);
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