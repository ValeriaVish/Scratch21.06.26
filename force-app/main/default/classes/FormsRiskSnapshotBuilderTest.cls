/**
 * @description Unit tests for FormsRiskSnapshotBuilder
 * Covers buildNewPolicySnapshot (NEW + CHANGE) and buildCurrentPolicySnapshot
 */
@isTest
private class FormsRiskSnapshotBuilderTest {
    // ─── Helpers ────────────────────────────────────────────────────────────

    private static Map<String, Object> riskCalcInput(
        String vat,
        String joinDate,
        Decimal medical,
        Decimal professional
    ) {
        return new Map<String, Object>{
            'VAT' => vat,
            'policyNumber' => 'RISK-NEW-001',
            'JoinDate' => joinDate,
            'RetireAge' => 67,
            'MedicalSupplement' => medical,
            'ProfessionalSupplement' => professional
        };
    }

    private static Map<String, Object> riskCalcResults(Decimal insuredSalary) {
        return new Map<String, Object>{ 'insuredSalary' => insuredSalary };
    }

    // ─── buildNewPolicySnapshot — NEW op ────────────────────────────────────

    @isTest
    static void testNewOp_BasicFields() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '15/03/2025',
            1.5,
            2.0
        );
        Map<String, Object> calcResults = riskCalcResults(12000);

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            null,
            client.Id,
            '5',
            'Risk',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        System.assertEquals(
            1,
            (Integer) np.get('PolicyStatusId'),
            'NEW op PolicyStatusId = 1'
        );
        System.assertEquals(1, (Integer) np.get('PlanType'), 'PlanType = 1');
        System.assertEquals(
            'RISK-NEW-001',
            (String) np.get('AccountNumber'),
            'AccountNumber from input'
        );
        System.assertEquals(
            17,
            (Integer) np.get('PolicyPresetId'),
            'PolicyPresetId = 17 (RISK)'
        );
        System.assertEquals(
            '2025-03-15T00:00:00+02:00',
            (String) np.get('StartDate'),
            'StartDate converted from DD/MM/YYYY'
        );
        System.assertEquals(
            67,
            (Integer) np.get('RetirementAge'),
            'RetirementAge from input'
        );
        System.assertEquals(
            '0',
            (String) np.get('AgentNumber'),
            'AgentNumber defaults to 0 for NEW'
        );
        System.assertEquals(
            12000.0,
            (Decimal) np.get('InsuredSalary'),
            'InsuredSalary from results'
        );
        System.assertEquals(
            1.5,
            (Decimal) np.get('MedicalSupplement'),
            'MedicalSupplement from input'
        );
        System.assertEquals(
            2.0,
            (Decimal) np.get('ProfessionalSupplement'),
            'ProfessionalSupplement from input'
        );
    }

    @isTest
    static void testNewOp_NoPolicyIdOrParent() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(10000);

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                null,
                client.Id,
                '5',
                'Risk',
                calcInput,
                calcResults,
                null
            );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        System.assert(
            !np.containsKey('PolicyId'),
            'NEW op must not include PolicyId'
        );
        System.assert(
            !np.containsKey('ParentPolicyId'),
            'NEW op must not include ParentPolicyId'
        );
        System.assert(
            !np.containsKey('ReplacedPolicies'),
            'NEW op must not include ReplacedPolicies'
        );
        System.assert(
            !np.containsKey('PoliciesExchanged'),
            'NEW op must not include PoliciesExchanged'
        );
    }

    @isTest
    static void testNewOp_BlankJoinDate_DefaultsToToday() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(10000);

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                null,
                client.Id,
                '5',
                'Risk',
                calcInput,
                calcResults,
                null
            );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        String expectedToday = FormsEnumMapper.formatTodayISO();
        System.assertEquals(
            expectedToday,
            (String) np.get('StartDate'),
            'Blank JoinDate defaults to today'
        );
    }

    @isTest
    static void testNewOp_NullMedicalAndProfessional_DefaultToZero() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Map<String, Object> calcInput = new Map<String, Object>{
            'VAT' => carrier.Vat_Number__c,
            'policyNumber' => 'RISK-002',
            'JoinDate' => '01/01/2025',
            'RetireAge' => 67
            // MedicalSupplement and ProfessionalSupplement omitted
        };
        Map<String, Object> calcResults = riskCalcResults(10000);

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                null,
                client.Id,
                '5',
                'Risk',
                calcInput,
                calcResults,
                null
            );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        System.assertEquals(
            0.0,
            (Decimal) np.get('MedicalSupplement'),
            'Null MedicalSupplement defaults to 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) np.get('ProfessionalSupplement'),
            'Null ProfessionalSupplement defaults to 0.0'
        );
    }

    @isTest
    static void testNewOp_NoPensionFields() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(10000);

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                null,
                client.Id,
                '5',
                'Risk',
                calcInput,
                calcResults,
                null
            );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        // Pension-only fields must be absent
        System.assert(
            !np.containsKey('TemporaryRisk'),
            'Risk policy must not include TemporaryRisk'
        );
        System.assert(
            !np.containsKey('FreeLancerAllocationPercentage'),
            'Risk policy must not include FreeLancerAllocationPercentage'
        );
        System.assert(
            !np.containsKey('PensionFundRoute'),
            'Risk policy must not include PensionFundRoute'
        );
    }

    // ─── buildNewPolicySnapshot — CHANGE op ─────────────────────────────────

    @isTest
    static void testChangeOp_IncludesPolicyIdAndParent() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createRiskPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.5,
            1.0
        );
        Map<String, Object> calcResults = riskCalcResults(15000);

        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                policy.Id,
                client.Id,
                '3',
                'Risk',
                calcInput,
                calcResults,
                existedForm
            );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        System.assert(
            np.containsKey('PolicyId'),
            'CHANGE op must include PolicyId'
        );
        System.assert(
            np.containsKey('ParentPolicyId'),
            'CHANGE op must include ParentPolicyId'
        );
        System.assertEquals(
            0,
            (Integer) np.get('ParentPolicyId'),
            'CHANGE op new policy ParentPolicyId must be 0 (service sets it on the existing policy)'
        );
        System.assertNotEquals(
            null,
            np.get('PolicyId'),
            'PolicyId must not be null'
        );
        System.assertEquals(
            1,
            (Integer) np.get('PolicyStatusId'),
            'CHANGE op PolicyStatusId = 1 (NEW)'
        );
    }

    @isTest
    static void testChangeOp_AgentNumberFromPolicy() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        // Create agent
        Map<String, Schema.RecordTypeInfo> rtMap = SObjectType.Account.getRecordTypeInfosByDeveloperName();
        Id agencyRTId = rtMap.containsKey('Agency')
            ? rtMap.get('Agency').getRecordTypeId()
            : null;
        Account profitCenter = new Account(
            Name = 'Test PC',
            RecordTypeId = agencyRTId,
            ProFin__Mobile_Phone__c = '0600000000'
        );
        insert profitCenter;
        Agent_Number__c agent = new Agent_Number__c(
            Agent_Number_in_the_Insure__c = '999888777',
            Insurance_Company__c = carrier.Id,
            Profit_Center__c = profitCenter.Id
        );
        insert agent;

        Id riskRTId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Risk')
            .getRecordTypeId();
        Life_Policy__c policy = new Life_Policy__c(
            RecordTypeId = riskRTId,
            Insured_Person__c = client.Id,
            Carrier__c = carrier.Id,
            Agent_Number__c = agent.Id,
            Insurance_Company__c = carrier.Id,
            Profit_Center__c = profitCenter.Id,
            Policy_Number__c = 'RISK-AGENT-001',
            First_Joining_Date__c = Date.today().addYears(-1),
            Insured_Salary__c = 12000,
            Retirement_Age__c = 67
        );
        insert policy;
        insert new Policy_Coverage__c(
            Life_Policy__c = policy.Id,
            Contact__c = client.Id,
            Coverage_Starting_Date__c = Date.today().addYears(-1),
            Medical_Addition_In_Percentages_Per__c = 0.0,
            Professional_Addition_Rate_Per__c = 0.0
        );

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(12000);
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                policy.Id,
                client.Id,
                '3',
                'Risk',
                calcInput,
                calcResults,
                existedForm
            );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        System.assertEquals(
            '999888777',
            (String) np.get('AgentNumber'),
            'AgentNumber from existingPolicy'
        );
    }

    @isTest
    static void testChangeOp_BlankJoinDate_ThrowsException() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createRiskPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(10000);
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        try {
            new FormsSnapshotService()
                .buildSnapshots(
                    policy.Id,
                    client.Id,
                    '3',
                    'Risk',
                    calcInput,
                    calcResults,
                    existedForm
                );
            System.assert(
                false,
                'Expected FormsException for blank StartDate on CHANGE op'
            );
        } catch (FormsException e) {
            System.assert(
                e.getMessage().contains('StartDate'),
                'Exception must mention StartDate'
            );
        }
        Test.stopTest();
    }

    // ─── buildCurrentPolicySnapshot ─────────────────────────────────────────

    @isTest
    static void testCurrentPolicy_BasicFields() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createRiskPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(15000);
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                policy.Id,
                client.Id,
                '3',
                'Risk',
                calcInput,
                calcResults,
                existedForm
            );
        Test.stopTest();

        Map<String, Object> cp = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );
        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        System.assertNotEquals(
            null,
            cp.get('PolicyId'),
            'Current PolicyId generated'
        );
        System.assertEquals(
            0,
            (Integer) cp.get('PersonId'),
            'Current PersonId = 0'
        );
        // The service sets currentPolicy.ParentPolicyId = newPolicy.PolicyId
        // (2Team convention: "here is the policy ID that is replacing me")
        System.assertEquals(
            (Integer) np.get('PolicyId'),
            (Integer) cp.get('ParentPolicyId'),
            'Current ParentPolicyId must equal the new replacement policy PolicyId'
        );
        System.assertEquals(
            2,
            (Integer) cp.get('PolicyStatusId'),
            'Current PolicyStatusId = 2 (Exists) for Active SF policy'
        );
        System.assertEquals(
            17,
            (Integer) cp.get('PolicyPresetId'),
            'Current PolicyPresetId = 17'
        );
        System.assertEquals(1, (Integer) cp.get('PlanType'), 'PlanType = 1');
        System.assertEquals(
            'RISK-001',
            (String) cp.get('AccountNumber'),
            'AccountNumber from policy'
        );
    }

    @isTest
    static void testCurrentPolicy_CoverageFields_WithCoverage() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Id riskRTId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Risk')
            .getRecordTypeId();
        Life_Policy__c policy = new Life_Policy__c(
            RecordTypeId = riskRTId,
            Insured_Person__c = client.Id,
            Carrier__c = carrier.Id,
            Policy_Number__c = 'RISK-COV-001',
            First_Joining_Date__c = Date.newInstance(2023, 6, 1),
            Insured_Salary__c = 18000,
            Retirement_Age__c = 67
        );
        insert policy;
        insert new Policy_Coverage__c(
            Life_Policy__c = policy.Id,
            Contact__c = client.Id,
            Coverage_Starting_Date__c = Date.newInstance(2023, 6, 1),
            Medical_Addition_In_Percentages_Per__c = 3.5,
            Professional_Addition_Rate_Per__c = 1.25
        );

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/06/2023',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(18000);
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                policy.Id,
                client.Id,
                '3',
                'Risk',
                calcInput,
                calcResults,
                existedForm
            );
        Test.stopTest();

        Map<String, Object> cp = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );

        System.assertEquals(
            3.5,
            (Decimal) cp.get('MedicalSupplement'),
            'MedicalSupplement from coverage'
        );
        System.assertEquals(
            1.25,
            (Decimal) cp.get('ProfessionalSupplement'),
            'ProfessionalSupplement from coverage'
        );
        System.assertEquals(
            '2023-06-01T00:00:00+02:00',
            (String) cp.get('StartDate'),
            'StartDate from First_Joining_Date__c'
        );
        System.assertEquals(
            10000.0,
            (Decimal) cp.get('InsuredSalary'),
            'InsuredSalary from existedPolicyForm.Salary (not from Insured_Salary__c)'
        );
    }

    @isTest
    static void testCurrentPolicy_CoverageFields_NoCoverage_DefaultsToZero() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Id riskRTId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Risk')
            .getRecordTypeId();
        Life_Policy__c policy = new Life_Policy__c(
            RecordTypeId = riskRTId,
            Insured_Person__c = client.Id,
            Carrier__c = carrier.Id,
            Policy_Number__c = 'RISK-NOCOV-001',
            First_Joining_Date__c = Date.today().addYears(-1),
            Insured_Salary__c = 10000,
            Retirement_Age__c = 67
        );
        insert policy;
        // No Policy_Coverage__c inserted

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(10000);
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                policy.Id,
                client.Id,
                '3',
                'Risk',
                calcInput,
                calcResults,
                existedForm
            );
        Test.stopTest();

        Map<String, Object> cp = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );

        System.assertEquals(
            0.0,
            (Decimal) cp.get('MedicalSupplement'),
            'No coverage: MedicalSupplement = 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cp.get('ProfessionalSupplement'),
            'No coverage: ProfessionalSupplement = 0.0'
        );
    }

    @isTest
    static void testCurrentPolicy_MissingStartDate_ThrowsException() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();

        Id riskRTId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Risk')
            .getRecordTypeId();
        Life_Policy__c policy = new Life_Policy__c(
            RecordTypeId = riskRTId,
            Insured_Person__c = client.Id,
            Carrier__c = carrier.Id,
            Policy_Number__c = 'RISK-NODATE-001',
            First_Joining_Date__c = null,
            Insured_Salary__c = 10000,
            Retirement_Age__c = 67
        );
        insert policy;

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(10000);
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        try {
            new FormsSnapshotService()
                .buildSnapshots(
                    policy.Id,
                    client.Id,
                    '3',
                    'Risk',
                    calcInput,
                    calcResults,
                    existedForm
                );
            System.assert(
                false,
                'Expected FormsException for missing First_Joining_Date__c'
            );
        } catch (FormsException e) {
            System.assert(
                e.getMessage().contains('StartDate'),
                'Exception must mention StartDate'
            );
        }
        Test.stopTest();
    }

    @isTest
    static void testCurrentPolicy_EmptyArrayFields() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createRiskPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = riskCalcInput(
            carrier.Vat_Number__c,
            '01/01/2025',
            0.0,
            0.0
        );
        Map<String, Object> calcResults = riskCalcResults(15000);
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                policy.Id,
                client.Id,
                '3',
                'Risk',
                calcInput,
                calcResults,
                existedForm
            );
        Test.stopTest();

        Map<String, Object> cp = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );

        System.assertEquals(
            new List<Object>(),
            (List<Object>) cp.get('ReplacedPolicies'),
            'ReplacedPolicies must be empty array'
        );
        System.assertEquals(
            new List<Object>(),
            (List<Object>) cp.get('PoliciesExchanged'),
            'PoliciesExchanged must be empty array'
        );
    }
}