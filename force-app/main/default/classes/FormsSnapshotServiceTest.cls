/**
 * @description Test class for FormsSnapshotService
 */
@isTest
private class FormsSnapshotServiceTest {
    @isTest
    static void testBuildSnapshots_PensionNew() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        ); // New

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        // Execute
        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        // Assert
        System.assertNotEquals(
            null,
            result.newPolicySnapshotJson,
            'New policy JSON should be populated'
        );
        System.assertEquals(
            null,
            result.existedPolicySnapshotJson,
            'Current policy should be null for New operation'
        );
        System.assertNotEquals(
            null,
            result.clientJson,
            'Client JSON should be populated'
        );

        // Verify JSON structure
        Map<String, Object> newPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        System.assertEquals(
            5,
            newPolicy.get('PolicyPresetId'),
            'Should be Pension preset'
        );

        Map<String, Object> clientMap = (Map<String, Object>) JSON.deserializeUntyped(
            result.clientJson
        );
        System.assertEquals(
            0,
            (Integer) clientMap.get('PersonId'),
            'Client PersonId must be 0'
        );
    }

    @isTest
    static void testBuildSnapshots_PensionChange() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        FormsTestDataFactory.createOperation(client.Id, policy.Id, '3'); // Change

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        // Execute
        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '3',
            'Pension',
            calcInput,
            calcResults,
            existedForm
        );
        Test.stopTest();

        // Assert
        System.assertNotEquals(
            null,
            result.newPolicySnapshotJson,
            'New policy JSON should be populated'
        );
        System.assertNotEquals(
            null,
            result.existedPolicySnapshotJson,
            'Current policy JSON should be populated for Change'
        );

        Map<String, Object> currentPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );
        System.assertEquals(
            2,
            (Integer) currentPolicy.get('PolicyStatusId'),
            'Old policy PolicyStatusId should mirror original SF status (Active → Exists = 2)'
        );
        System.assertNotEquals(
            null,
            result.clientJson,
            'Client JSON should be populated'
        );

        Map<String, Object> newPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        // New policy ParentPolicyId = 0 — replacement policy does not point back
        System.assertEquals(
            0,
            (Integer) newPolicy.get('ParentPolicyId'),
            'New policy ParentPolicyId must be 0 (replacement has no parent)'
        );

        // Current policy ParentPolicyId = new policy's PolicyId — points to its replacement
        System.assertEquals(
            (Integer) newPolicy.get('PolicyId'),
            (Integer) currentPolicy.get('ParentPolicyId'),
            'Current policy ParentPolicyId must reference the new replacement policy'
        );

        // BalanceForPension always comes from newPolicyForm
        System.assertEquals(
            0.0,
            (Decimal) newPolicy.get('BalanceForPension'),
            'BalanceForPension should come from newPolicyForm'
        );

        // EmployerAllocationPercentage from newPolicyForm (already decimal)
        Decimal empAlloc = (Decimal) newPolicy.get(
            'EmployerAllocationPercentage'
        );
        System.assertEquals(
            0.065,
            empAlloc.setScale(3),
            'EmployerAllocationPercentage should come from newPolicyForm'
        );

        // EmployeeAllocationPercentage from newPolicyForm (already decimal)
        Decimal eeAlloc = (Decimal) newPolicy.get(
            'EmployeeAllocationPercentage'
        );
        System.assertEquals(
            0.06,
            eeAlloc.setScale(2),
            'EmployeeAllocationPercentage should come from newPolicyForm'
        );

        // ManagementFeeOfAccumulatedAmount from newPolicyForm (already decimal)
        Decimal mgmtFee = (Decimal) newPolicy.get(
            'ManagementFeeOfAccumulatedAmount'
        );
        System.assertEquals(
            0.0005,
            mgmtFee.setScale(4),
            'ManagementFeeOfAccumulatedAmount should come from newPolicyForm'
        );

        // PensionFundRoute on new policy — from newPolicyForm.InsuranceRoute ('108' → 108)
        System.assertEquals(
            108,
            (Integer) newPolicy.get('PensionFundRoute'),
            'newPolicy.PensionFundRoute must equal Integer(newPolicyForm.InsuranceRoute)'
        );

        // PensionFundRoute on current policy — from existedPolicyForm.InsuranceRoute ('101' → 101)
        System.assertEquals(
            101,
            (Integer) currentPolicy.get('PensionFundRoute'),
            'currentPolicy.PensionFundRoute must equal Integer(existedPolicyForm.InsuranceRoute)'
        );
    }

    @isTest
    static void testPensionNewPolicy_NewFields_Present() {
        // Verify all new pension fields are present in a NEW operation snapshot
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Employee'
        );
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        // #1 FreeLancerAllocationPercentage hardcoded 0.16
        System.assertEquals(
            0.16,
            (Decimal) np.get('FreeLancerAllocationPercentage'),
            'FreeLancerAllocationPercentage should be 0.16'
        );

        // #3 TemporaryRisk = false (no dates on policy)
        System.assertEquals(
            false,
            (Boolean) np.get('TemporaryRisk'),
            'TemporaryRisk should be false when no dates set'
        );

        // #5 AgentNumber = '0' (no agent number on policy)
        System.assertEquals(
            '0',
            (String) np.get('AgentNumber'),
            'AgentNumber should default to 0'
        );

        // #6/#10 CombinedCapitalPercentage = 0
        System.assertEquals(
            0,
            (Integer) np.get('CombinedCapitalPercentage'),
            'CombinedCapitalPercentage should be 0'
        );

        // #14 PensionAllowanceRelatives from calculatorResults
        System.assertEquals(
            1000.0,
            (Decimal) np.get('PensionAllowanceRelatives'),
            'PensionAllowanceRelatives from results'
        );

        // #15 PensionAllowanceSpouse from calculatorResults
        System.assertEquals(
            2000.0,
            (Decimal) np.get('PensionAllowanceSpouse'),
            'PensionAllowanceSpouse from results'
        );

        // #16 PensionAllowanceChildren from calculatorResults
        System.assertEquals(
            500.0,
            (Decimal) np.get('PensionAllowanceChildren'),
            'PensionAllowanceChildren from results'
        );

        // #17 PensionFactor from calculatorResults.hCoff
        System.assertEquals(
            198.76,
            (Decimal) np.get('PensionFactor'),
            'PensionFactor from hCoff'
        );

        // #18 FutureValue from calculatorResults.totalPidion
        System.assertEquals(
            2590289.84,
            (Decimal) np.get('FutureValue'),
            'FutureValue from totalPidion'
        );

        // #19 FundStatus = 0 (Employee)
        System.assertEquals(
            0,
            (Integer) np.get('FundStatus'),
            'FundStatus should be 0 for Employee'
        );
    }

    @isTest
    static void testTemporaryRisk_BothDates_Expired() {
        // TemporaryRisk = false when expiration date is in the past
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id,
            Date.today().addDays(-365), // effective: 1 year ago
            Date.today().addDays(-10) // expiration: 10 days ago (expired)
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        ); // Active

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '3',
            'Pension',
            calcInput,
            calcResults,
            existedForm
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        System.assertEquals(
            false,
            (Boolean) np.get('TemporaryRisk'),
            'TemporaryRisk should be false: expiration passed'
        );
    }

    @isTest
    static void testFundStatus_ControllingShareholderMapsToOwner() {
        // Controlling Shareholder should map to 2 (Owner)
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Controlling Shareholder'
        );
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        System.assertEquals(
            2,
            (Integer) np.get('FundStatus'),
            'Controlling Shareholder should map to FundStatus 2 (Owner)'
        );
    }

    @isTest
    static void testFundStatus_UnmappedStatus_NoSalaryCode_ReturnsShowOnAny() {
        // Unmapped status with no SalaryCode fallback should return 9999
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Pensioner'
        );
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        calcInput.remove('SalaryCode');
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        System.assertEquals(
            9999,
            (Integer) np.get('FundStatus'),
            'Unmapped status with no SalaryCode should default to 9999 (ShowOnAnyFundStatus)'
        );
    }

    @isTest
    static void testFundStatus_UnmappedStatus_WithSalaryCode_UsesFallback() {
        // Unmapped status but SalaryCode available should use SalaryCode fallback
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Pensioner'
        );
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        calcInput.put('SalaryCode', '0');
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        System.assertEquals(
            0,
            (Integer) np.get('FundStatus'),
            'Unmapped status with SalaryCode 0 should fallback to FundStatus 0 (Employee)'
        );
    }

    @isTest
    static void testFundStatus_NullEmploymentStatus_FallsBackToSalaryCode() {
        // When Employment_Status__c is null, FundStatus should derive from SalaryCode
        Contact client = FormsTestDataFactory.createClientWithFamily(null);
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        calcInput.put('SalaryCode', '0'); // Employee
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        System.assertEquals(
            0,
            (Integer) np.get('FundStatus'),
            'Null Employment_Status__c with SalaryCode 0 should fallback to FundStatus 0 (Employee)'
        );
    }

    @isTest
    static void testFundStatus_NullEmploymentStatus_FreelancerSalaryCode() {
        // When Employment_Status__c is null and SalaryCode is '1', FundStatus should be 1
        Contact client = FormsTestDataFactory.createClientWithFamily(null);
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        calcInput.put('SalaryCode', '1'); // Freelancer
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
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
            (Integer) np.get('FundStatus'),
            'Null Employment_Status__c with SalaryCode 1 should fallback to FundStatus 1 (Freelancer)'
        );
    }

    @isTest
    static void testFundStatus_IndependentMapsToFreelancer() {
        // Independent should map to 1 (Freelancer)
        Contact client = FormsTestDataFactory.createClientWithFamily(
            'Independent'
        );
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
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
            (Integer) np.get('FundStatus'),
            'Independent should map to FundStatus 1 (Freelancer)'
        );
    }

    @isTest
    static void testClientSnapshot_RelatedPersons_FromFormData() {
        // The client snapshot must reflect exactly what the agent saw in the calculator form.
        // No silent re-querying of Secondary_Insured__c — the form is the single source of truth.
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        // Form includes a spouse (RelationToClient='1') and a child (RelationToClient='2').
        // This mirrors what pratCalculator.js builds from Secondary_Insured__r + Family_Member__c.
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        calcInput.put(
            'RelatedPersons',
            new List<Object>{
                new Map<String, Object>{
                    'RelationToClient' => '1',
                    'FirstName' => 'שירה',
                    'LastName' => 'אורן',
                    'Birthdate' => '1985-06-15',
                    'isMale' => false,
                    'Pid' => '200000001'
                },
                new Map<String, Object>{
                    'RelationToClient' => '2',
                    'FirstName' => 'טל',
                    'LastName' => 'אורן',
                    'Birthdate' => '2015-03-10',
                    'isMale' => true,
                    'Pid' => ''
                }
            }
        );
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> cl = (Map<String, Object>) JSON.deserializeUntyped(
            result.clientJson
        );
        List<Object> relatedPersons = (List<Object>) cl.get('RelatedPersons');

        System.assertEquals(
            2,
            relatedPersons.size(),
            'RelatedPersons must contain 2 entries (spouse + child) from the form'
        );

        Map<String, Object> spouse = (Map<String, Object>) relatedPersons[0];
        System.assertEquals(
            'שירה',
            (String) spouse.get('FirstName'),
            'Spouse FirstName must come from form data'
        );
        System.assertEquals(
            1,
            (Integer) spouse.get('RelationToClient'),
            'Spouse RelationToClient must be 1'
        );
        System.assert(
            ((String) spouse.get('Birthdate')).startsWith('1985-06-15'),
            'Spouse Birthdate must be formatted from YYYY-MM-DD form value'
        );
        System.assertEquals(
            false,
            (Boolean) spouse.get('IsMale'),
            'Spouse IsMale must be false (form entry)'
        );

        Map<String, Object> child = (Map<String, Object>) relatedPersons[1];
        System.assertEquals(
            'טל',
            (String) child.get('FirstName'),
            'Child FirstName must come from form data'
        );
        System.assertEquals(
            2,
            (Integer) child.get('RelationToClient'),
            'Child RelationToClient must be 2'
        );
        System.assert(
            ((String) child.get('Birthdate')).startsWith('2015-03-10'),
            'Child Birthdate must be formatted from YYYY-MM-DD form value'
        );
        System.assertEquals(
            true,
            (Boolean) child.get('IsMale'),
            'Child IsMale must be true (form default)'
        );
    }

    @isTest
    static void testClientSnapshot_RelatedPersons_EmptyWhenFormHasNone() {
        // When the agent removes all related persons (or the form has none),
        // client.RelatedPersons must be empty — no silent SF queries.
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        // Explicitly clear RelatedPersons to simulate agent removing all entries
        calcInput.put('RelatedPersons', new List<Object>());
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            '5',
            'Pension',
            calcInput,
            calcResults,
            null
        );
        Test.stopTest();

        Map<String, Object> cl = (Map<String, Object>) JSON.deserializeUntyped(
            result.clientJson
        );
        List<Object> relatedPersons = (List<Object>) cl.get('RelatedPersons');

        System.assertEquals(
            0,
            relatedPersons.size(),
            'RelatedPersons must be empty when the agent cleared them — no SF fallback'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Transfer operation snapshot tests
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testBuildSnapshots_PensionTransfer_ProducesTwoSnapshots() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        calcInput.put('_detectedChangeType', 'TRANSFER');
        calcInput.put('_transferPolicyStatusId', '11');
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        );

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            policy.Id,
            client.Id,
            FormsEnumMapper.OPERATION_TRANSFER,
            'Pension',
            calcInput,
            calcResults,
            existedForm
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            result.newPolicySnapshotJson,
            'TRANSFER op must produce newPolicySnapshotJson'
        );
        System.assertNotEquals(
            null,
            result.existedPolicySnapshotJson,
            'TRANSFER op must produce existedPolicySnapshotJson (before policy)'
        );
        System.assertEquals(
            '11',
            result.transferPolicyStatusId,
            'SnapshotResult must carry transferPolicyStatusId for FormsPayloadService'
        );

        Map<String, Object> newPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        Map<String, Object> beforePolicy = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );

        // New policy: PolicyStatusId = 1 (NEW) — destination policy
        System.assertEquals(
            1,
            (Integer) newPolicy.get('PolicyStatusId'),
            'New policy PolicyStatusId must be 1 (NEW) for TRANSFER'
        );

        // New policy has PolicyId, ParentPolicyId, ReplacedPolicies, PoliciesExchanged (all set for TRANSFER like CHANGE)
        System.assertNotEquals(
            null,
            newPolicy.get('PolicyId'),
            'New policy must have a PolicyId for TRANSFER'
        );
        System.assertEquals(
            0,
            (Integer) newPolicy.get('ParentPolicyId'),
            'New policy ParentPolicyId must be 0 (will be set to afterId at payload time)'
        );

        // Before policy: ParentPolicyId points to new policy (set by FormsSnapshotService)
        System.assertEquals(
            (Integer) newPolicy.get('PolicyId'),
            (Integer) beforePolicy.get('ParentPolicyId'),
            'Before policy ParentPolicyId must reference the new policy (will be re-wired to afterId at payload time)'
        );
    }

    @isTest
    static void testBuildSnapshots_PensionTransfer_DefaultStatusIdIsNull_WhenNotSet() {
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        calcInput.put('_detectedChangeType', 'TRANSFER');
        // No _transferPolicyStatusId set — simulates missing UI selection
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        Map<String, Object> existedForm = FormsTestDataFactory.createMockExistedPolicyForm(
            '1'
        );

        Test.startTest();
        FormsSnapshotService.SnapshotResult result = new FormsSnapshotService()
            .buildSnapshots(
                policy.Id,
                client.Id,
                FormsEnumMapper.OPERATION_TRANSFER,
                'Pension',
                calcInput,
                calcResults,
                existedForm
            );
        Test.stopTest();

        System.assertEquals(
            null,
            result.transferPolicyStatusId,
            'transferPolicyStatusId must be null when not provided by LWC'
        );
    }
}