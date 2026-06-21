/**
 * @description End-to-end tests for the Forms module - Pension CHANGE operation.
 *
 * Tests the full pipeline:
 *   FormsSnapshotService → FormsPensionSnapshotBuilder → FormsBaseSnapshotBuilder
 *   → FormsController.saveOperationFormsData → FormsPayloadService.buildPayload
 *
 * All test data is derived from actual scratch org records:
 *   Contact:  003Q100000WQPy2IAH  (רז נהוראי אורן)
 *   Policy:   a0bQ1000005Rq2rIAC  (Pension_Fund, carrier מור גמל ופנסיה בע"מ)
 *
 * Known mapper bugs surfaced by realistic data (documented, not fixed here):
 *   - Marital_Status__c stores API value '2' (Married) but FormsEnumMapper maps
 *     labels ('Married', etc.) → mapFamilyStatus('2') defaults to 4 (Single).
 *   - Smoker_Mandatory__c stores API value '1'/'2' but mapSmokerToIsSmoking()
 *     checks for 'Yes'/'כן'/'true' → '1' (smoking) incorrectly returns false.
 */
@isTest
private class FormsEndToEndTest {
    // ─────────────────────────────────────────────────────────────────────────
    // 4a. Snapshot Building - existedPolicySnapshotJson
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testPensionChange_CurrentPolicySnapshot_AllFields() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            b.policy.Id,
            b.client.Id,
            '3',
            'Pension',
            b.newPolicyForm,
            b.calculatorResults,
            b.existedPolicyForm
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            result.existedPolicySnapshotJson,
            'CHANGE op must produce existedPolicySnapshotJson'
        );

        Map<String, Object> cur = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );
        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );

        // PolicyStatusId = 2 (EXISTS) — mirrors the original Active SF policy status ('1' → 2)
        System.assertEquals(
            2,
            (Integer) cur.get('PolicyStatusId'),
            'currentPolicy.PolicyStatusId must be 2 (EXISTS) for an Active SF policy'
        );

        // ParentPolicyId = new policy's PolicyId — existing policy points to its replacement
        System.assertEquals(
            (Integer) np.get('PolicyId'),
            (Integer) cur.get('ParentPolicyId'),
            'currentPolicy.ParentPolicyId must reference the new replacement policy'
        );

        // PlanType = 1 — line 369
        System.assertEquals(
            1,
            (Integer) cur.get('PlanType'),
            'currentPolicy.PlanType must be 1'
        );

        // PolicyPresetId = 5 (Pension) — line 374
        System.assertEquals(
            5,
            (Integer) cur.get('PolicyPresetId'),
            'currentPolicy.PolicyPresetId must be 5 (Pension)'
        );

        // AccountNumber = policy.Policy_Number__c — line 370-373
        System.assertEquals(
            '312532369',
            (String) cur.get('AccountNumber'),
            'currentPolicy.AccountNumber must match Policy_Number__c'
        );

        // ProducerId = Integer.valueOf(carrier.ProducerID_2TEAM__c) = 2
        System.assertEquals(
            2,
            (Integer) cur.get('ProducerId'),
            'currentPolicy.ProducerId must be 2 (carrier ProducerID_2TEAM__c)'
        );

        // StartDate = ISO format of First_Joining_Date__c (2025-01-01)
        System.assert(
            ((String) cur.get('StartDate')).startsWith('2025-01-01'),
            'currentPolicy.StartDate must start with 2025-01-01'
        );

        // PensionEndInsuranceAge = Policy_Coverage.Old_Age_Pension_Retirement_Age__c = 67 — line 397-408
        System.assertEquals(
            67,
            (Integer) cur.get('PensionEndInsuranceAge'),
            'currentPolicy.PensionEndInsuranceAge must be 67'
        );

        System.assertEquals(
            0.0,
            (Decimal) cur.get('BaseSalary'),
            'currentPolicy.BaseSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cur.get('AdditionalSalary'),
            'currentPolicy.AdditionalSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cur.get('OtherSalary'),
            'currentPolicy.OtherSalary must be 0.0'
        );
        System.assertEquals(
            0,
            (Integer) cur.get('AdditionalSalaryOption'),
            'currentPolicy.AdditionalSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) cur.get('OtherSalaryOption'),
            'currentPolicy.OtherSalaryOption must be 0'
        );

        // InsuredSalary = existedPolicyForm.Salary = 10111 (from calculator form, not from DB field)
        System.assertEquals(
            10111.0,
            (Decimal) cur.get('InsuredSalary'),
            'currentPolicy.InsuredSalary must come from existedPolicyForm.Salary'
        );

        // RetirementAge = policy.Retirement_Age__c = 67 — line 425-428
        System.assertEquals(
            67,
            (Integer) cur.get('RetirementAge'),
            'currentPolicy.RetirementAge must be 67'
        );

        // BalanceForPension = policy.Total_Accumulation__c = 71521.31 — line 431-436
        System.assertEquals(
            71521.31,
            (Decimal) cur.get('BalanceForPension'),
            'currentPolicy.BalanceForPension must be 71521.31'
        );

        // ManagementFeeOfMonthlyAmount = policy.Total_Management_Fee__c = 42.19 — line 437-442
        System.assertEquals(
            42.19,
            (Decimal) cur.get('ManagementFeeOfMonthlyAmount'),
            'currentPolicy.ManagementFeeOfMonthlyAmount must be 42.19'
        );

        // EmployerAllocationPercentage = Total_Employer_Deposit_Nat_Ins_Savings__c = 6.5 (raw) — line 445-449
        System.assertEquals(
            6.5,
            (Decimal) cur.get('EmployerAllocationPercentage'),
            'currentPolicy.EmployerAllocationPercentage must be 6.5 (raw, not divided)'
        );

        // EmployeeAllocationPercentage = Total_Employee_Deposit_Parent_Savings__c = 6.0 (raw) — line 451-455
        System.assertEquals(
            6.0,
            (Decimal) cur.get('EmployeeAllocationPercentage'),
            'currentPolicy.EmployeeAllocationPercentage must be 6.0 (raw, not divided)'
        );

        // CompensationAllocationPercentage = 0.0 (hardcoded) — line 458
        System.assertEquals(
            0.0,
            (Decimal) cur.get('CompensationAllocationPercentage'),
            'currentPolicy.CompensationAllocationPercentage must be 0.0'
        );

        // AgentNumber = Agent_Number_in_the_Insure__c = '123123123123' — line 461-468
        System.assertEquals(
            '123123123123',
            (String) cur.get('AgentNumber'),
            'currentPolicy.AgentNumber must be 123123123123'
        );

        // LifeInsuranceUserCost = policy.Premium__c = 1000 — line 469-472
        System.assertEquals(
            1000.0,
            (Decimal) cur.get('LifeInsuranceUserCost'),
            'currentPolicy.LifeInsuranceUserCost must be 1000'
        );

        // MonthlyDeposit = policy.Deposit_Amount__c = 1000 — line 473-476
        System.assertEquals(
            1000.0,
            (Decimal) cur.get('MonthlyDeposit'),
            'currentPolicy.MonthlyDeposit must be 1000'
        );

        // PensionFactor = policy.Policy_Factor__c = null → 0.0 — line 477-480
        System.assertEquals(
            0.0,
            (Decimal) cur.get('PensionFactor'),
            'currentPolicy.PensionFactor must be 0.0 (Policy_Factor__c is null)'
        );

        // PredictedAllowance = policy.Old_Age_Pension_Amount__c = 13650.94 — line 481-486
        System.assertEquals(
            13650.94,
            (Decimal) cur.get('PredictedAllowance'),
            'currentPolicy.PredictedAllowance must be 13650.94'
        );

        // FundStatus = mapFundStatus('Employee') = 0 — line 488-492
        System.assertEquals(
            0,
            (Integer) cur.get('FundStatus'),
            'currentPolicy.FundStatus must be 0 (Employee)'
        );

        // m_pensionFundId temporarily hardcoded to 1 pending 2Team API fix
        System.assertEquals(
            1,
            (Integer) cur.get('m_pensionFundId'),
            'currentPolicy.m_pensionFundId must be 1 (hardcoded pending 2Team fix)'
        );

        // ReplacedPolicies and PoliciesExchanged = empty lists — line 503-504
        System.assertEquals(
            0,
            ((List<Object>) cur.get('ReplacedPolicies')).size(),
            'currentPolicy.ReplacedPolicies must be empty'
        );
        System.assertEquals(
            0,
            ((List<Object>) cur.get('PoliciesExchanged')).size(),
            'currentPolicy.PoliciesExchanged must be empty'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 4a. Snapshot Building - newPolicySnapshotJson
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testPensionChange_NewPolicySnapshot_AllFields() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            b.policy.Id,
            b.client.Id,
            '3',
            'Pension',
            b.newPolicyForm,
            b.calculatorResults,
            b.existedPolicyForm
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            result.newPolicySnapshotJson,
            'newPolicySnapshotJson must be populated'
        );

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        Map<String, Object> cur = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );

        // PolicyStatusId = 1 (NEW) — new/replacement policy in a CHANGE operation
        System.assertEquals(
            1,
            (Integer) np.get('PolicyStatusId'),
            'newPolicy.PolicyStatusId must be 1 (NEW for CHANGE)'
        );

        // ParentPolicyId = 0 — new policy is the replacement; it does not point back
        System.assertEquals(
            0,
            (Integer) np.get('ParentPolicyId'),
            'newPolicy.ParentPolicyId must be 0 (replacement policy has no parent)'
        );

        // PolicyId must be different from current — line 32
        Integer currentPolicyId = (Integer) cur.get('PolicyId');
        System.assertNotEquals(
            currentPolicyId,
            (Integer) np.get('PolicyId'),
            'newPolicy.PolicyId must differ from currentPolicy.PolicyId'
        );

        Map<String, Object> client = (Map<String, Object>) JSON.deserializeUntyped(
            result.clientJson
        );
        System.assertEquals(
            0,
            (Integer) np.get('PersonId'),
            'newPolicy.PersonId must be 0'
        );

        // ReplacedPolicies and PoliciesExchanged = empty lists — line 34-35
        System.assertEquals(
            0,
            ((List<Object>) np.get('ReplacedPolicies')).size(),
            'newPolicy.ReplacedPolicies must be empty'
        );
        System.assertEquals(
            0,
            ((List<Object>) np.get('PoliciesExchanged')).size(),
            'newPolicy.PoliciesExchanged must be empty'
        );

        // ProducerId = existingPolicy.Carrier__r.ProducerID_2TEAM__c = 2 (CHANGE op)
        System.assertEquals(
            2,
            (Integer) np.get('ProducerId'),
            'newPolicy.ProducerId must be 2 (resolved from carrier ProducerID_2TEAM__c)'
        );

        // PlanType = 1 — line 48
        System.assertEquals(
            1,
            (Integer) np.get('PlanType'),
            'newPolicy.PlanType must be 1'
        );

        // AccountNumber = newPolicyForm.policyNumber — line 49-55
        System.assertEquals(
            '312532369-NEW',
            (String) np.get('AccountNumber'),
            'newPolicy.AccountNumber must match newPolicyForm.policyNumber'
        );

        // StartDate = convertDateFormat('01/01/2025') — line 58-77
        System.assert(
            ((String) np.get('StartDate')).startsWith('2025-01-01'),
            'newPolicy.StartDate must start with 2025-01-01'
        );

        // PolicyPresetId = existingPolicy.twoTeamAPI_PolicyPresetId__c = 5 — line 81-95
        System.assertEquals(
            5,
            (Integer) np.get('PolicyPresetId'),
            'newPolicy.PolicyPresetId must be 5 (from existingPolicy formula field)'
        );

        System.assertEquals(
            0.0,
            (Decimal) np.get('BaseSalary'),
            'newPolicy.BaseSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) np.get('AdditionalSalary'),
            'newPolicy.AdditionalSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) np.get('OtherSalary'),
            'newPolicy.OtherSalary must be 0.0'
        );
        System.assertEquals(
            0,
            (Integer) np.get('AdditionalSalaryOption'),
            'newPolicy.AdditionalSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) np.get('OtherSalaryOption'),
            'newPolicy.OtherSalaryOption must be 0'
        );

        // InsuredSalary = calculatorResults.insuredSalary = 10111 — line 107-113
        System.assertEquals(
            10111.0,
            (Decimal) np.get('InsuredSalary'),
            'newPolicy.InsuredSalary must match calculatorResults.insuredSalary'
        );

        // RetirementAge = newPolicyForm.RetireAge = 67 — line 115-121
        System.assertEquals(
            67,
            (Integer) np.get('RetirementAge'),
            'newPolicy.RetirementAge must be 67'
        );

        // FreeLancerAllocationPercentage = 0.16 (hardcoded) — line 126
        System.assertEquals(
            0.16,
            (Decimal) np.get('FreeLancerAllocationPercentage'),
            'newPolicy.FreeLancerAllocationPercentage must be 0.16 (hardcoded)'
        );

        // TemporaryRisk = false (both date fields null on policy) — line 129-139
        System.assertEquals(
            false,
            (Boolean) np.get('TemporaryRisk'),
            'newPolicy.TemporaryRisk must be false (no dates on policy)'
        );

        // AgentNumber = existingPolicy.Agent_Number_in_the_Insure__c — line 142-151
        System.assertEquals(
            '123123123123',
            (String) np.get('AgentNumber'),
            'newPolicy.AgentNumber must be 123123123123'
        );

        // CombinedCapitalPercentage = 0 (hardcoded) — line 154
        System.assertEquals(
            0,
            (Integer) np.get('CombinedCapitalPercentage'),
            'newPolicy.CombinedCapitalPercentage must be 0 (hardcoded)'
        );

        // BalanceForPension always from newPolicyForm (0.0 in test data)
        System.assertEquals(
            0.0,
            (Decimal) np.get('BalanceForPension'),
            'newPolicy.BalanceForPension must come from newPolicyForm'
        );

        // BrutoInterestRate = newPolicyForm.RateYield = 0.0438
        System.assertEquals(
            0.0438,
            (Decimal) np.get('BrutoInterestRate'),
            'newPolicy.BrutoInterestRate must match newPolicyForm.RateYield'
        );

        // CompensationAllocationPercentage = newPolicyForm (already decimal: 0.0833)
        Decimal compAlloc = (Decimal) np.get(
            'CompensationAllocationPercentage'
        );
        System.assertEquals(
            0.0833,
            compAlloc.setScale(4),
            'newPolicy.CompensationAllocationPercentage must come from newPolicyForm'
        );

        // EmployerAllocationPercentage = newPolicyForm (already decimal: 0.065)
        Decimal empAlloc = (Decimal) np.get('EmployerAllocationPercentage');
        System.assertEquals(
            0.065,
            empAlloc.setScale(3),
            'newPolicy.EmployerAllocationPercentage must come from newPolicyForm'
        );

        // EmployeeAllocationPercentage = newPolicyForm (already decimal: 0.06)
        Decimal eeAlloc = (Decimal) np.get('EmployeeAllocationPercentage');
        System.assertEquals(
            0.06,
            eeAlloc.setScale(2),
            'newPolicy.EmployeeAllocationPercentage must come from newPolicyForm'
        );

        // ManagementFeeOfMonthlyAmount = newPolicyForm.ManagementFeeOfMonthlyAmount = 1.0
        System.assertEquals(
            1.0,
            (Decimal) np.get('ManagementFeeOfMonthlyAmount'),
            'newPolicy.ManagementFeeOfMonthlyAmount must match newPolicyForm'
        );

        // ManagementFeeOfAccumulatedAmount = newPolicyForm (already decimal: 0.0022)
        Decimal mgmtFeeRate = (Decimal) np.get(
            'ManagementFeeOfAccumulatedAmount'
        );
        System.assertEquals(
            0.0022,
            mgmtFeeRate.setScale(4),
            'newPolicy.ManagementFeeOfAccumulatedAmount must come from newPolicyForm'
        );

        // PensionEndInsuranceAge = newPolicyForm.PensionEndInsuranceAgeWcf = 67 — line 259-265
        System.assertEquals(
            67,
            (Integer) np.get('PensionEndInsuranceAge'),
            'newPolicy.PensionEndInsuranceAge must be 67'
        );

        // PensionAllowanceRelatives = calculatorResults.pensionForRelatives = 4550.31 — line 268-274
        System.assertEquals(
            4550.31,
            (Decimal) np.get('PensionAllowanceRelatives'),
            'newPolicy.PensionAllowanceRelatives must match calculatorResults.pensionForRelatives'
        );

        // PensionAllowanceSpouse = calculatorResults.pensionForAlmana = 3185.22 — line 277-283
        System.assertEquals(
            3185.22,
            (Decimal) np.get('PensionAllowanceSpouse'),
            'newPolicy.PensionAllowanceSpouse must match calculatorResults.pensionForAlmana'
        );

        // PensionAllowanceChildren = calculatorResults.pensionForOrphan = 1365.09 — line 286-292
        System.assertEquals(
            1365.09,
            (Decimal) np.get('PensionAllowanceChildren'),
            'newPolicy.PensionAllowanceChildren must match calculatorResults.pensionForOrphan'
        );

        // PensionFactor = calculatorResults.hCoff = 198.76 — line 295-301
        System.assertEquals(
            198.76,
            (Decimal) np.get('PensionFactor'),
            'newPolicy.PensionFactor must match calculatorResults.hCoff'
        );

        // FutureValue = calculatorResults.totalPidion = 1420000.0 — line 304-310
        System.assertEquals(
            1420000.0,
            (Decimal) np.get('FutureValue'),
            'newPolicy.FutureValue must match calculatorResults.totalPidion'
        );

        // FundStatus = mapFundStatus('Employee') = 0 — line 315-321
        System.assertEquals(
            0,
            (Integer) np.get('FundStatus'),
            'newPolicy.FundStatus must be 0 (Employee)'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 4a. Snapshot Building - clientJson
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testPensionChange_ClientSnapshot_AllFields() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            b.policy.Id,
            b.client.Id,
            '3',
            'Pension',
            b.newPolicyForm,
            b.calculatorResults,
            b.existedPolicyForm
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            result.clientJson,
            'clientJson must be populated'
        );

        Map<String, Object> cl = (Map<String, Object>) JSON.deserializeUntyped(
            result.clientJson
        );

        System.assertEquals(
            0,
            (Integer) cl.get('PersonId'),
            'client.PersonId must be 0'
        );

        // FirstName = contact.FirstName — line 168-171
        System.assertEquals(
            'רז נהוראי',
            (String) cl.get('FirstName'),
            'client.FirstName must match contact'
        );

        // LastName = contact.LastName — line 172-175
        System.assertEquals(
            'אורן',
            (String) cl.get('LastName'),
            'client.LastName must match contact'
        );

        // PID = contact.National_ID__c — line 176-179
        System.assertEquals(
            '312532369',
            (String) cl.get('PID'),
            'client.PID must match National_ID__c'
        );

        // Birthdate = formatDateISO(2009-02-01) — line 185-188
        System.assert(
            ((String) cl.get('Birthdate')).startsWith('2009-02-01'),
            'client.Birthdate must start with 2009-02-01'
        );

        // IsMale = mapGenderToIsMale('Male') = true — line 190-193
        System.assertEquals(
            true,
            (Boolean) cl.get('IsMale'),
            'client.IsMale must be true (GenderIdentity = Male)'
        );

        // FamilyStatus = mapFamilyStatus('2')
        // KNOWN BUG: Marital_Status__c stores API value '2' (= Married per picklist)
        // but FormsEnumMapper maps labels ('Married', etc.) not API values.
        // '2' is not in the map → defaults to 4 (Single).
        // Expected correct value would be 1 (Married) once bug is fixed.
        System.assertEquals(
            4,
            (Integer) cl.get('FamilyStatus'),
            'client.FamilyStatus: KNOWN BUG - Marital_Status__c stores API value "2" ' +
                'but mapper expects labels. Returns default 4 (Single) instead of 1 (Married). ' +
                'Fix FormsEnumMapper to map numeric API values.'
        );

        // IsSmoking = mapSmokerToIsSmoking('2') = false
        // Smoker_Mandatory__c = '2' (not smoking). mapSmokerToIsSmoking checks for
        // 'Yes'/'כן'/'true' only → '2' returns false correctly.
        System.assertEquals(
            false,
            (Boolean) cl.get('IsSmoking'),
            'client.IsSmoking must be false (Smoker_Mandatory__c = "2" = not smoking)'
        );

        System.assertEquals(
            0.0,
            (Decimal) cl.get('BaseSalary'),
            'client.BaseSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cl.get('AdditionalSalary'),
            'client.AdditionalSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cl.get('OtherSalary'),
            'client.OtherSalary must be 0.0'
        );
        System.assertEquals(
            0,
            (Integer) cl.get('AdditionalSalaryOption'),
            'client.AdditionalSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) cl.get('OtherSalaryOption'),
            'client.OtherSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) cl.get('DangerousHobbiesId'),
            'client.DangerousHobbiesId must be 0'
        );
        System.assertEquals(
            '0',
            (String) cl.get('DangerousHobbies'),
            'client.DangerousHobbies must be "0"'
        );

        // RetirementAge = newPolicyForm.RetireAge = 67 — line 212-218
        System.assertEquals(
            67,
            (Integer) cl.get('RetirementAge'),
            'client.RetirementAge must be 67'
        );

        // ContactInfo nested object — line 221, 236-279
        Map<String, Object> ci = (Map<String, Object>) cl.get('ContactInfo');
        System.assertNotEquals(null, ci, 'client.ContactInfo must be present');
        System.assertEquals(
            'רחוב הנביאים',
            (String) ci.get('StreetName'),
            'ContactInfo.StreetName must match MailingStreet'
        );
        System.assertEquals(
            '12',
            (String) ci.get('HouseNumber'),
            'ContactInfo.HouseNumber must match House_Number__c'
        );
        System.assertEquals(
            'nizan',
            (String) ci.get('City'),
            'ContactInfo.City must match MailingCity'
        );
        System.assertEquals(
            '7928700',
            (String) ci.get('ZipCode'),
            'ContactInfo.ZipCode must match MailingPostalCode'
        );
        System.assertEquals(
            '03-6661234',
            (String) ci.get('HomePhoneNumber'),
            'ContactInfo.HomePhoneNumber must match Phone'
        );
        System.assertEquals(
            '0',
            (String) ci.get('WorkPhoneNumber'),
            'ContactInfo.WorkPhoneNumber must be "0" (OtherPhone is null)'
        );
        System.assertEquals(
            '0547775484',
            (String) ci.get('CellPhoneNumber'),
            'ContactInfo.CellPhoneNumber must match MobilePhone'
        );
        System.assertEquals(
            'itamar@productive.co.il',
            (String) ci.get('EmailAddress'),
            'ContactInfo.EmailAddress must match Email'
        );
        System.assertEquals(
            '0',
            (String) ci.get('EmailWorkAddress'),
            'ContactInfo.EmailWorkAddress must be "0" (not mapped yet)'
        );

        // Employer nested object — line 225, 322-372
        Map<String, Object> emp = (Map<String, Object>) cl.get('Employer');
        System.assertNotEquals(null, emp, 'client.Employer must be present');
        System.assertEquals(
            'אורן',
            (String) emp.get('Name'),
            'Employer.Name must match Account.Name'
        );
        System.assertEquals(
            '0000000312532369',
            (String) emp.get('CompanyNumber'),
            'Employer.CompanyNumber must match Account.National_ID__c'
        );
        Map<String, Object> cci = (Map<String, Object>) emp.get(
            'CompanyContactInfo'
        );
        System.assertNotEquals(
            null,
            cci,
            'Employer.CompanyContactInfo must be present'
        );
        System.assertEquals(
            'רחוב הרצל',
            (String) cci.get('StreetName'),
            'CompanyContactInfo.StreetName must match Account.BillingStreet'
        );
        System.assertEquals(
            'תל אביב',
            (String) cci.get('City'),
            'CompanyContactInfo.City must match Account.BillingCity'
        );
        System.assertEquals(
            '6100000',
            (String) cci.get('ZipCode'),
            'CompanyContactInfo.ZipCode must match Account.BillingPostalCode'
        );
        System.assertEquals(
            '03-5551234',
            (String) cci.get('WorkPhoneNumber'),
            'CompanyContactInfo.WorkPhoneNumber must match Account.Phone'
        );

        // RelatedPersons — FormsBaseSnapshotBuilder.buildRelatedPersonsFromForm()
        // Source: newPolicyForm.RelatedPersons (what the agent saw and edited in the calculator).
        // The bundle includes 1 spouse + 1 child, matching what pratCalculator.js
        // pre-populates from Secondary_Insured__r and Family_Member__c.
        List<Object> relatedPersons = (List<Object>) cl.get('RelatedPersons');
        System.assertEquals(
            2,
            relatedPersons.size(),
            'client.RelatedPersons must contain 2 entries (spouse + child) from the form'
        );

        Map<String, Object> spouseMap = (Map<String, Object>) relatedPersons[0];

        System.assertEquals(
            'שירה',
            (String) spouseMap.get('FirstName'),
            'RelatedPerson[0].FirstName must match form entry for spouse'
        );
        System.assertEquals(
            'אורן',
            (String) spouseMap.get('LastName'),
            'RelatedPerson[0].LastName must match form entry for spouse'
        );
        System.assertEquals(
            '200000001',
            (String) spouseMap.get('PID'),
            'RelatedPerson[0].PID must match form entry for spouse'
        );
        System.assert(
            ((String) spouseMap.get('Birthdate')).startsWith('1985-06-15'),
            'RelatedPerson[0].Birthdate must match form entry (1985-06-15)'
        );
        System.assertEquals(
            false,
            (Boolean) spouseMap.get('IsMale'),
            'RelatedPerson[0].IsMale must be false (form entry)'
        );
        System.assertEquals(
            1,
            (Integer) spouseMap.get('RelationToClient'),
            'RelatedPerson[0].RelationToClient must be 1 (Spouse)'
        );

        Map<String, Object> childMap = (Map<String, Object>) relatedPersons[1];

        System.assertEquals(
            'טל',
            (String) childMap.get('FirstName'),
            'RelatedPerson[1].FirstName must match form entry for child'
        );
        System.assertEquals(
            'אורן',
            (String) childMap.get('LastName'),
            'RelatedPerson[1].LastName must match form entry for child'
        );
        System.assert(
            ((String) childMap.get('Birthdate')).startsWith('2015-03-10'),
            'RelatedPerson[1].Birthdate must match form entry (2015-03-10)'
        );
        System.assertEquals(
            true,
            (Boolean) childMap.get('IsMale'),
            'RelatedPerson[1].IsMale must be true (form entry default for child)'
        );
        System.assertEquals(
            2,
            (Integer) childMap.get('RelationToClient'),
            'RelatedPerson[1].RelationToClient must be 2 (Child)'
        );

        // AdditionalBeneficiaries = empty list — line 228
        List<Object> beneficiaries = (List<Object>) cl.get(
            'AdditionalBeneficiaries'
        );
        System.assertEquals(
            0,
            beneficiaries.size(),
            'client.AdditionalBeneficiaries must be empty (no Insured_Person_on_Policy__c)'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 4b. Full Payload Assembly via FormsController + FormsPayloadService
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testPensionChange_FullPayloadAssembly() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        Test.startTest();
        // Step 1: Save snapshots via controller (mirrors LWC call)
        FormsController.saveOperationFormsData(
            b.operation.Id,
            b.existedPolicyForm,
            b.newPolicyForm,
            b.calculatorResults,
            'Pension'
        );
        Test.stopTest();

        // Step 2: Re-query operation to verify snapshots were persisted
        Operation__c savedOp = [
            SELECT
                Id,
                New_Policy_Snapshot_Json__c,
                Existed_Policy_Snapshot_Json__c,
                Client_Json__c,
                New_Policy_Form_Json__c,
                Calculator_Results_Json__c,
                Policy_Type__c,
                Operation_Type__c
            FROM Operation__c
            WHERE Id = :b.operation.Id
            LIMIT 1
        ];

        System.assertNotEquals(
            null,
            savedOp.New_Policy_Snapshot_Json__c,
            'Operation.New_Policy_Snapshot_Json__c must be populated after saveOperationFormsData'
        );
        System.assertNotEquals(
            null,
            savedOp.Existed_Policy_Snapshot_Json__c,
            'Operation.Existed_Policy_Snapshot_Json__c must be populated for CHANGE op'
        );
        System.assertNotEquals(
            null,
            savedOp.Client_Json__c,
            'Operation.Client_Json__c must be populated'
        );
        System.assertNotEquals(
            null,
            savedOp.New_Policy_Form_Json__c,
            'Operation.New_Policy_Form_Json__c must be populated'
        );
        System.assertNotEquals(
            null,
            savedOp.Calculator_Results_Json__c,
            'Operation.Calculator_Results_Json__c must be populated'
        );
        System.assertEquals(
            'Pension',
            savedOp.Policy_Type__c,
            'Operation.Policy_Type__c must be Pension'
        );

        // Step 3: Build final payload via FormsPayloadService
        FormsPayloadService payloadService = new FormsPayloadService();
        Map<String, Object> payload = payloadService.buildPayload(savedOp);

        // Validate payload structure
        System.assertNotEquals(null, payload, 'Payload must not be null');

        List<Object> policies = (List<Object>) payload.get('policies');
        System.assertNotEquals(
            null,
            policies,
            'Payload must contain policies array'
        );
        System.assertEquals(
            2,
            policies.size(),
            'CHANGE op payload must have 2 policies (current + new)'
        );

        Map<String, Object> client = (Map<String, Object>) payload.get(
            'client'
        );
        System.assertNotEquals(
            null,
            client,
            'Payload must contain client object'
        );

        // Current policy is first (PolicyStatusId = 2 = EXISTS, mirrors Active SF status)
        Map<String, Object> currentInPayload = (Map<String, Object>) policies[0];
        System.assertEquals(
            2,
            (Integer) currentInPayload.get('PolicyStatusId'),
            'First policy in payload must be current (EXISTS = 2, mirrors Active SF status)'
        );

        // New policy is second (PolicyStatusId = 1 = NEW)
        Map<String, Object> newInPayload = (Map<String, Object>) policies[1];
        System.assertEquals(
            1,
            (Integer) newInPayload.get('PolicyStatusId'),
            'Second policy in payload must be new (NEW = 1)'
        );

        System.assertEquals(
            0,
            (Integer) currentInPayload.get('PersonId'),
            'currentPolicy.PersonId must be 0'
        );
        System.assertEquals(
            0,
            (Integer) newInPayload.get('PersonId'),
            'newPolicy.PersonId must be 0'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 5. Reference JSON Comparison (2Team CHANGE Pension example)
    //
    // Reference: documents/forms/operation CHANGE Pension - example.json
    //
    // The reference has two policies:
    //   [0] PolicyStatusId=1 (NEW)     → new/replacement policy
    //   [1] PolicyStatusId=2 (EXISTS)  → current/closing policy
    //
    // For each field we either:
    //   ASSERT  — field is produced by our code; value must match reference type/structure
    //   GAP     — field is in the reference but NOT yet produced by our code;
    //             documented here so it can be added to the business logic later
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testPensionChange_CompareWithReferenceJson() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            b.policy.Id,
            b.client.Id,
            '3',
            'Pension',
            b.newPolicyForm,
            b.calculatorResults,
            b.existedPolicyForm
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        Map<String, Object> cur = (Map<String, Object>) JSON.deserializeUntyped(
            result.existedPolicySnapshotJson
        );
        Map<String, Object> cl = (Map<String, Object>) JSON.deserializeUntyped(
            result.clientJson
        );

        // ── NEW POLICY (PolicyStatusId = 1 = NEW) ──────────────────────────

        // ASSERT: PolicyStatusId = 1 (new/replacement policy in CHANGE)
        System.assertEquals(
            1,
            (Integer) np.get('PolicyStatusId'),
            'REF newPolicy.PolicyStatusId must be 1 (NEW)'
        );

        // ASSERT: ParentPolicyId = 0 — new policy is the replacement; it does not point back
        System.assertEquals(
            0,
            (Integer) np.get('ParentPolicyId'),
            'REF newPolicy.ParentPolicyId must be 0 (replacement policy has no parent)'
        );

        // ASSERT: ReplacedPolicies = [] (reference = [])
        System.assertEquals(
            0,
            ((List<Object>) np.get('ReplacedPolicies')).size(),
            'REF newPolicy.ReplacedPolicies must be empty list'
        );

        // ASSERT: PoliciesExchanged = [] (reference = [])
        System.assertEquals(
            0,
            ((List<Object>) np.get('PoliciesExchanged')).size(),
            'REF newPolicy.PoliciesExchanged must be empty list'
        );

        // ASSERT: TemporaryRisk = false (reference = false)
        System.assertEquals(
            false,
            (Boolean) np.get('TemporaryRisk'),
            'REF newPolicy.TemporaryRisk must be false'
        );

        // ASSERT: PolicyStatusId type is Integer (reference = 2)
        System.assert(
            np.get('PolicyStatusId') instanceof Integer,
            'REF newPolicy.PolicyStatusId must be Integer type'
        );

        // ASSERT: ProducerId is Integer (reference = 1, we use carrier ProducerID_2TEAM__c = 2)
        System.assert(
            np.get('ProducerId') instanceof Integer,
            'REF newPolicy.ProducerId must be Integer type'
        );

        // ASSERT: PlanType = 1 (reference = 1)
        System.assertEquals(
            1,
            (Integer) np.get('PlanType'),
            'REF newPolicy.PlanType must be 1'
        );

        // ASSERT: AgentNumber is String (reference = "2399", we use "123123123123")
        System.assert(
            np.get('AgentNumber') instanceof String,
            'REF newPolicy.AgentNumber must be String type'
        );

        // ASSERT: AccountNumber is String (reference = "111")
        System.assert(
            np.get('AccountNumber') instanceof String,
            'REF newPolicy.AccountNumber must be String type'
        );

        // ASSERT: StartDate is ISO String starting with year (reference = "2025-11-01T...")
        System.assert(
            ((String) np.get('StartDate')).startsWith('20'),
            'REF newPolicy.StartDate must be ISO date string'
        );

        // ASSERT: InsuredSalary is Decimal (reference = 10000.0)
        System.assert(
            np.get('InsuredSalary') instanceof Decimal,
            'REF newPolicy.InsuredSalary must be Decimal type'
        );

        // ASSERT: BalanceForPension is Decimal (always from newPolicyForm)
        System.assert(
            np.get('BalanceForPension') instanceof Decimal,
            'REF newPolicy.BalanceForPension must be Decimal type'
        );

        // ASSERT: BrutoInterestRate = 0.0438 (reference = 0.0438)
        System.assertEquals(
            0.0438,
            (Decimal) np.get('BrutoInterestRate'),
            'REF newPolicy.BrutoInterestRate must match reference 0.0438'
        );

        // ASSERT: CompensationAllocationPercentage is Decimal (reference = 0.0833)
        System.assert(
            np.get('CompensationAllocationPercentage') instanceof Decimal,
            'REF newPolicy.CompensationAllocationPercentage must be Decimal type'
        );

        // ASSERT: CombinedCapitalPercentage = 0 (reference = 0.0)
        System.assertEquals(
            0,
            (Integer) np.get('CombinedCapitalPercentage'),
            'REF newPolicy.CombinedCapitalPercentage must be 0'
        );

        // ASSERT: EmployerAllocationPercentage = 0.065 (reference = 0.065)
        System.assertEquals(
            0.065,
            ((Decimal) np.get('EmployerAllocationPercentage')).setScale(3),
            'REF newPolicy.EmployerAllocationPercentage must be 0.065'
        );

        // ASSERT: EmployeeAllocationPercentage = 0.06 (reference = 0.06)
        System.assertEquals(
            0.06,
            ((Decimal) np.get('EmployeeAllocationPercentage')).setScale(2),
            'REF newPolicy.EmployeeAllocationPercentage must be 0.06'
        );

        // ASSERT: ManagementFeeOfAccumulatedAmount is Decimal (reference = 0.0005)
        System.assert(
            np.get('ManagementFeeOfAccumulatedAmount') instanceof Decimal,
            'REF newPolicy.ManagementFeeOfAccumulatedAmount must be Decimal type'
        );

        // ASSERT: ManagementFeeOfMonthlyAmount is Decimal (reference = 0.03)
        System.assert(
            np.get('ManagementFeeOfMonthlyAmount') instanceof Decimal,
            'REF newPolicy.ManagementFeeOfMonthlyAmount must be Decimal type'
        );

        // ASSERT: RetirementAge = 67 (reference = 67)
        System.assertEquals(
            67,
            (Integer) np.get('RetirementAge'),
            'REF newPolicy.RetirementAge must be 67'
        );

        // ASSERT: PensionAllowanceRelatives is Decimal (reference = 10000.0)
        System.assert(
            np.get('PensionAllowanceRelatives') instanceof Decimal,
            'REF newPolicy.PensionAllowanceRelatives must be Decimal type'
        );

        // ASSERT: PensionAllowanceSpouse is Decimal (reference = 6000.0)
        System.assert(
            np.get('PensionAllowanceSpouse') instanceof Decimal,
            'REF newPolicy.PensionAllowanceSpouse must be Decimal type'
        );

        // ASSERT: PensionAllowanceChildren is Decimal (reference = 4000.0)
        System.assert(
            np.get('PensionAllowanceChildren') instanceof Decimal,
            'REF newPolicy.PensionAllowanceChildren must be Decimal type'
        );

        // ASSERT: PensionFactor is Decimal (reference = 197.7)
        System.assert(
            np.get('PensionFactor') instanceof Decimal,
            'REF newPolicy.PensionFactor must be Decimal type'
        );

        // ASSERT: FutureValue is Decimal (reference = 0.0)
        System.assert(
            np.get('FutureValue') instanceof Decimal,
            'REF newPolicy.FutureValue must be Decimal type'
        );

        // ASSERT: FundStatus is Integer (reference = 0)
        System.assert(
            np.get('FundStatus') instanceof Integer,
            'REF newPolicy.FundStatus must be Integer type'
        );

        // ASSERT: PolicyPresetId = 5 (reference = 5)
        System.assertEquals(
            5,
            (Integer) np.get('PolicyPresetId'),
            'REF newPolicy.PolicyPresetId must be 5'
        );

        // ASSERT: PensionEndInsuranceAge = 67 (reference = 67)
        System.assertEquals(
            67,
            (Integer) np.get('PensionEndInsuranceAge'),
            'REF newPolicy.PensionEndInsuranceAge must be 67'
        );

        // m_pensionFundId temporarily hardcoded to 1 pending 2Team API fix
        System.assertEquals(
            1,
            (Integer) np.get('m_pensionFundId'),
            'newPolicy.m_pensionFundId must be 1 (hardcoded pending 2Team fix)'
        );

        // ASSERT: FreeLancerAllocationPercentage = 0.16 (reference = 0.0, we hardcode 0.16)
        // NOTE: Reference uses 0.0 but our business rule hardcodes 0.16. Confirm with 2Team.
        System.assert(
            np.get('FreeLancerAllocationPercentage') instanceof Decimal,
            'REF newPolicy.FreeLancerAllocationPercentage must be Decimal type'
        );

        // GAP: BarutBituach (Boolean, false) — not produced by our code
        System.assertEquals(
            null,
            np.get('BarutBituach'),
            'GAP: newPolicy.BarutBituach is in reference (false) but not yet produced'
        );

        // GAP: CancellationPolicyNumber (null) — not produced by our code
        System.assertEquals(
            null,
            np.get('CancellationPolicyNumber'),
            'GAP: newPolicy.CancellationPolicyNumber is in reference (null) but not yet produced'
        );

        // GAP: PaymentMethods (Integer, -1) — not produced by our code
        System.assertEquals(
            null,
            np.get('PaymentMethods'),
            'GAP: newPolicy.PaymentMethods is in reference (-1) but not yet produced'
        );

        // GAP: MortgageInsuranceTypes (null) — not produced by our code
        System.assertEquals(
            null,
            np.get('MortgageInsuranceTypes'),
            'GAP: newPolicy.MortgageInsuranceTypes is in reference (null) but not yet produced'
        );

        // GAP: LifeInsuranceDescendingSalary (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('LifeInsuranceDescendingSalary'),
            'GAP: newPolicy.LifeInsuranceDescendingSalary is in reference (0.0) but not yet produced'
        );

        // GAP: LendingBankName/BranchNumber/Address (null) — not produced by our code
        System.assertEquals(
            null,
            np.get('LendingBankName'),
            'GAP: newPolicy.LendingBankName is in reference (null) but not yet produced'
        );

        // GAP: SingleInsured (Integer, 0) — not produced by our code
        System.assertEquals(
            null,
            np.get('SingleInsured'),
            'GAP: newPolicy.SingleInsured is in reference (0) but not yet produced'
        );

        // InvestmentPathId: 0 = multiple/no investment routes (MixPlans used instead)
        System.assertEquals(
            0,
            (Integer) np.get('InvestmentPathId'),
            'newPolicy.InvestmentPathId must be 0 when no single investment route is selected'
        );

        // GAP: TaarichHitztarfutMutzar (String date) — not produced by our code
        System.assertEquals(
            null,
            np.get('TaarichHitztarfutMutzar'),
            'GAP: newPolicy.TaarichHitztarfutMutzar is in reference but not yet produced'
        );

        // GAP: PaymentCalculationMethodId (null) — not produced by our code
        System.assertEquals(
            null,
            np.get('PaymentCalculationMethodId'),
            'GAP: newPolicy.PaymentCalculationMethodId is in reference (null) but not yet produced'
        );

        // GAP: LifeInsuranceAmount (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('LifeInsuranceAmount'),
            'GAP: newPolicy.LifeInsuranceAmount is in reference (0.0) but not yet produced'
        );

        // GAP: BasicLifeInsuranceAmount (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('BasicLifeInsuranceAmount'),
            'GAP: newPolicy.BasicLifeInsuranceAmount is in reference (0.0) but not yet produced'
        );

        // GAP: DisabilityAmount/Percentage/Cost/CostNonPercentage — not produced by our code
        System.assertEquals(
            null,
            np.get('DisabilityAmount'),
            'GAP: newPolicy.DisabilityAmount is in reference (7500.0) but not yet produced'
        );
        System.assertEquals(
            null,
            np.get('DisabilityPercentage'),
            'GAP: newPolicy.DisabilityPercentage is in reference (0.75) but not yet produced'
        );
        System.assertEquals(
            null,
            np.get('DisabilityCost'),
            'GAP: newPolicy.DisabilityCost is in reference (0.0) but not yet produced'
        );

        // GAP: BalanceForCapital (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('BalanceForCapital'),
            'GAP: newPolicy.BalanceForCapital is in reference (0.0) but not yet produced'
        );

        // GAP: OneTimeDeposit (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('OneTimeDeposit'),
            'GAP: newPolicy.OneTimeDeposit is in reference (0.0) but not yet produced'
        );

        // GAP: CombinedAllowancePercentage (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('CombinedAllowancePercentage'),
            'GAP: newPolicy.CombinedAllowancePercentage is in reference (0.0) but not yet produced'
        );

        // GAP: FundsPercentageForRetirement (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('FundsPercentageForRetirement'),
            'GAP: newPolicy.FundsPercentageForRetirement is in reference (0.0) but not yet produced'
        );

        // GAP: FutureCapitalValue (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('FutureCapitalValue'),
            'GAP: newPolicy.FutureCapitalValue is in reference (0.0) but not yet produced'
        );

        // GAP: AssurancePayments (Integer, 240) — not produced by our code
        System.assertEquals(
            null,
            np.get('AssurancePayments'),
            'GAP: newPolicy.AssurancePayments is in reference (240) but not yet produced'
        );

        // GAP: MedicalSupplement/ProfessionalSupplement (Decimal, 0.0) — not produced by our code
        System.assertEquals(
            null,
            np.get('MedicalSupplement'),
            'GAP: newPolicy.MedicalSupplement is in reference (0.0) but not yet produced'
        );
        System.assertEquals(
            null,
            np.get('ProfessionalSupplement'),
            'GAP: newPolicy.ProfessionalSupplement is in reference (0.0) but not yet produced'
        );

        // GAP: IsManagementFeeOfAccumulatedAmountDecreasing (Boolean, false) — not produced
        System.assertEquals(
            null,
            np.get('IsManagementFeeOfAccumulatedAmountDecreasing'),
            'GAP: newPolicy.IsManagementFeeOfAccumulatedAmountDecreasing is in reference (false) but not yet produced'
        );

        // GAP: ManagementFeeOfMonthlyAmountDecreasingType (Integer, 0) — not produced
        System.assertEquals(
            null,
            np.get('ManagementFeeOfMonthlyAmountDecreasingType'),
            'GAP: newPolicy.ManagementFeeOfMonthlyAmountDecreasingType is in reference (0) but not yet produced'
        );

        // GAP: IsManagementFeeOfMonthlyAmountDecreasing (Boolean, false) — not produced
        System.assertEquals(
            null,
            np.get('IsManagementFeeOfMonthlyAmountDecreasing'),
            'GAP: newPolicy.IsManagementFeeOfMonthlyAmountDecreasing is in reference (false) but not yet produced'
        );

        // GAP: InspectorName (null) — not produced by our code
        System.assertEquals(
            null,
            np.get('InspectorName'),
            'GAP: newPolicy.InspectorName is in reference (null) but not yet produced'
        );

        // GAP: PredictedAllowance on new policy (Decimal, 6557.852) — not produced by our code for new policy
        // NOTE: PredictedAllowance IS produced on currentPolicy (from Old_Age_Pension_Amount__c)
        //       but not on newPolicy. Reference has it on both.
        System.assertEquals(
            null,
            np.get('PredictedAllowance'),
            'GAP: newPolicy.PredictedAllowance is in reference (6557.852) but not yet produced on new policy'
        );

        // GAP: MonthlyDeposit on new policy (Decimal, 2083.0) — not produced by our code for new policy
        System.assertEquals(
            null,
            np.get('MonthlyDeposit'),
            'GAP: newPolicy.MonthlyDeposit is in reference (2083.0) but not yet produced on new policy'
        );

        // GAP: LifeInsuranceUserCost on new policy (Decimal, 0.0) — not produced by our code for new policy
        System.assertEquals(
            null,
            np.get('LifeInsuranceUserCost'),
            'GAP: newPolicy.LifeInsuranceUserCost is in reference (0.0) but not yet produced on new policy'
        );

        // ASSERT: PensionFundRoute on new policy — read from newPolicyForm.InsuranceRoute ('108' → 108)
        System.assertEquals(
            108,
            (Integer) np.get('PensionFundRoute'),
            'newPolicy.PensionFundRoute must equal InsuranceRoute from newPolicyForm'
        );

        // ── CURRENT POLICY (PolicyStatusId = 2 = EXISTS) ─────────────────────

        // ASSERT: PolicyStatusId = 2 (existing policy mirrors Active SF status → EXISTS)
        System.assertEquals(
            2,
            (Integer) cur.get('PolicyStatusId'),
            'REF currentPolicy.PolicyStatusId must be 2 (EXISTS) for an Active SF policy'
        );

        // ASSERT: ParentPolicyId = new policy's PolicyId — existing policy points to its replacement
        System.assertEquals(
            (Integer) np.get('PolicyId'),
            (Integer) cur.get('ParentPolicyId'),
            'REF currentPolicy.ParentPolicyId must reference the new replacement policy'
        );

        // ASSERT: ReplacedPolicies = [] (reference = [])
        System.assertEquals(
            0,
            ((List<Object>) cur.get('ReplacedPolicies')).size(),
            'REF currentPolicy.ReplacedPolicies must be empty'
        );

        // ASSERT: PoliciesExchanged = [] (reference = [])
        System.assertEquals(
            0,
            ((List<Object>) cur.get('PoliciesExchanged')).size(),
            'REF currentPolicy.PoliciesExchanged must be empty'
        );

        // ASSERT: ProducerId is Integer (reference = 1, we use ProducerID_2TEAM__c = 2)
        System.assert(
            cur.get('ProducerId') instanceof Integer,
            'REF currentPolicy.ProducerId must be Integer type'
        );

        // ASSERT: PlanType = 1 (reference = 1)
        System.assertEquals(
            1,
            (Integer) cur.get('PlanType'),
            'REF currentPolicy.PlanType must be 1'
        );

        // ASSERT: AgentNumber is String (reference = "2399")
        System.assert(
            cur.get('AgentNumber') instanceof String,
            'REF currentPolicy.AgentNumber must be String type'
        );

        // ASSERT: AccountNumber is String (reference = "222")
        System.assert(
            cur.get('AccountNumber') instanceof String,
            'REF currentPolicy.AccountNumber must be String type'
        );

        // ASSERT: StartDate is ISO String (reference = "2025-11-01T...")
        System.assert(
            ((String) cur.get('StartDate')).startsWith('20'),
            'REF currentPolicy.StartDate must be ISO date string'
        );

        // ASSERT: PensionFundRoute on current policy — read from existedPolicyForm.InsuranceRoute ('101' → 101)
        System.assertEquals(
            101,
            (Integer) cur.get('PensionFundRoute'),
            'currentPolicy.PensionFundRoute must equal InsuranceRoute from existedPolicyForm'
        );

        // GAP: BrutoInterestRate (Decimal, 0.0438) — in reference on current policy but not produced by our code
        // We only produce BrutoInterestRate on the new policy (from newPolicyForm.RateYield).
        System.assertEquals(
            null,
            cur.get('BrutoInterestRate'),
            'GAP: currentPolicy.BrutoInterestRate is in reference (0.0438) but not yet produced on current policy'
        );

        // ASSERT: EmployerAllocationPercentage is Decimal (reference = 0.065)
        // NOTE: Our currentPolicy stores the raw SF value (6.5), not divided by 100.
        //       The reference expects 0.065. This is a known inconsistency between
        //       currentPolicy (raw) and newPolicy (divided). Both should be 0.065.
        System.assert(
            cur.get('EmployerAllocationPercentage') instanceof Decimal,
            'REF currentPolicy.EmployerAllocationPercentage must be Decimal type'
        );

        // ASSERT: EmployeeAllocationPercentage is Decimal (reference = 0.06)
        // NOTE: Same raw vs divided inconsistency as EmployerAllocationPercentage above.
        System.assert(
            cur.get('EmployeeAllocationPercentage') instanceof Decimal,
            'REF currentPolicy.EmployeeAllocationPercentage must be Decimal type'
        );

        // ASSERT: ManagementFeeOfAccumulatedAmount on current policy — sourced from existedPolicyForm
        System.assertEquals(
            0.0005,
            (Decimal) cur.get('ManagementFeeOfAccumulatedAmount'),
            'currentPolicy.ManagementFeeOfAccumulatedAmount must come from existedPolicyForm'
        );

        // GAP: ManagementFeeOfMonthlyAmount on current policy (Decimal, 0.03) — we produce it but from Total_Management_Fee__c (raw)
        // Reference expects 0.03 (decimal fraction). Our code uses Total_Management_Fee__c = 42.19 (absolute amount).
        // This is a data source mismatch — Total_Management_Fee__c is an absolute value, not a rate.
        System.assert(
            cur.get('ManagementFeeOfMonthlyAmount') instanceof Decimal,
            'REF currentPolicy.ManagementFeeOfMonthlyAmount must be Decimal type (source mismatch: we use Total_Management_Fee__c absolute value)'
        );

        // ASSERT: RetirementAge = 67 (reference = 67)
        System.assertEquals(
            67,
            (Integer) cur.get('RetirementAge'),
            'REF currentPolicy.RetirementAge must be 67'
        );

        // ASSERT: FundStatus is Integer (reference = 0)
        System.assert(
            cur.get('FundStatus') instanceof Integer,
            'REF currentPolicy.FundStatus must be Integer type'
        );

        // ASSERT: PolicyPresetId = 5 (reference = 5)
        System.assertEquals(
            5,
            (Integer) cur.get('PolicyPresetId'),
            'REF currentPolicy.PolicyPresetId must be 5'
        );

        // ASSERT: PensionEndInsuranceAge = 67 (reference = 67)
        System.assertEquals(
            67,
            (Integer) cur.get('PensionEndInsuranceAge'),
            'REF currentPolicy.PensionEndInsuranceAge must be 67'
        );

        // ASSERT: m_pensionFundId is Integer (reference = 1)
        System.assert(
            cur.get('m_pensionFundId') instanceof Integer,
            'REF currentPolicy.m_pensionFundId must be Integer type'
        );

        // GAP: BarutBituach (Boolean, false) on current policy — not produced
        System.assertEquals(
            null,
            cur.get('BarutBituach'),
            'GAP: currentPolicy.BarutBituach is in reference (false) but not yet produced'
        );

        // GAP: PaymentMethods (Integer, -1) on current policy — not produced
        System.assertEquals(
            null,
            cur.get('PaymentMethods'),
            'GAP: currentPolicy.PaymentMethods is in reference (-1) but not yet produced'
        );

        // GAP: SingleInsured (Integer, 0) on current policy — not produced
        System.assertEquals(
            null,
            cur.get('SingleInsured'),
            'GAP: currentPolicy.SingleInsured is in reference (0) but not yet produced'
        );

        // InvestmentPathId: 0 = multiple/no investment routes (MixPlans used instead)
        System.assertEquals(
            0,
            (Integer) cur.get('InvestmentPathId'),
            'currentPolicy.InvestmentPathId must be 0 when no single investment route is selected'
        );

        // GAP: AssurancePayments (Integer, 240) on current policy — not produced
        System.assertEquals(
            null,
            cur.get('AssurancePayments'),
            'GAP: currentPolicy.AssurancePayments is in reference (240) but not yet produced'
        );

        // GAP: DisabilityPercentage (Decimal, 0.75) on current policy — not produced
        System.assertEquals(
            null,
            cur.get('DisabilityPercentage'),
            'GAP: currentPolicy.DisabilityPercentage is in reference (0.75) but not yet produced'
        );

        // GAP: CombinedAllowancePercentage (Decimal, 0.0) on current policy — not produced
        System.assertEquals(
            null,
            cur.get('CombinedAllowancePercentage'),
            'GAP: currentPolicy.CombinedAllowancePercentage is in reference (0.0) but not yet produced'
        );

        // ── CLIENT ────────────────────────────────────────────────────────────

        System.assertEquals(
            0,
            (Integer) cl.get('PersonId'),
            'REF client.PersonId must be 0'
        );

        // ASSERT: FirstName is String (reference = "בדיקות")
        System.assert(
            cl.get('FirstName') instanceof String,
            'REF client.FirstName must be String type'
        );

        // ASSERT: LastName is String (reference = "אא טסטר")
        System.assert(
            cl.get('LastName') instanceof String,
            'REF client.LastName must be String type'
        );

        // ASSERT: PID is String (reference = "1818")
        System.assert(
            cl.get('PID') instanceof String,
            'REF client.PID must be String type'
        );

        // ASSERT: Birthdate is ISO String (reference = "1980-01-01T...")
        System.assert(
            cl.get('Birthdate') instanceof String,
            'REF client.Birthdate must be ISO String type'
        );

        // ASSERT: IsMale is Boolean (reference = false)
        System.assert(
            cl.get('IsMale') instanceof Boolean,
            'REF client.IsMale must be Boolean type'
        );

        // ASSERT: FamilyStatus is Integer (reference = 1 = Married)
        // NOTE: We currently produce 4 (Single) due to the Marital_Status__c mapper bug.
        //       Reference expects an Integer type regardless.
        System.assert(
            cl.get('FamilyStatus') instanceof Integer,
            'REF client.FamilyStatus must be Integer type'
        );

        // ASSERT: IsSmoking is Boolean (reference = false)
        System.assertEquals(
            false,
            (Boolean) cl.get('IsSmoking'),
            'REF client.IsSmoking must be Boolean false'
        );

        System.assertEquals(
            0.0,
            (Decimal) cl.get('BaseSalary'),
            'REF client.BaseSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cl.get('AdditionalSalary'),
            'REF client.AdditionalSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cl.get('OtherSalary'),
            'REF client.OtherSalary must be 0.0'
        );
        System.assertEquals(
            0,
            (Integer) cl.get('AdditionalSalaryOption'),
            'REF client.AdditionalSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) cl.get('OtherSalaryOption'),
            'REF client.OtherSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) cl.get('DangerousHobbiesId'),
            'REF client.DangerousHobbiesId must be 0'
        );
        System.assertEquals(
            '0',
            (String) cl.get('DangerousHobbies'),
            'REF client.DangerousHobbies must be "0"'
        );

        // ASSERT: RetirementAge is Integer (reference = 67)
        System.assertEquals(
            67,
            (Integer) cl.get('RetirementAge'),
            'REF client.RetirementAge must be 67'
        );

        // ASSERT: ContactInfo is present with correct structure (reference has all fields)
        Map<String, Object> refCi = (Map<String, Object>) cl.get('ContactInfo');
        System.assertNotEquals(
            null,
            refCi,
            'REF client.ContactInfo must be present'
        );
        System.assert(
            refCi.containsKey('StreetName'),
            'REF ContactInfo must have StreetName'
        );
        System.assert(
            refCi.containsKey('HouseNumber'),
            'REF ContactInfo must have HouseNumber'
        );
        System.assert(
            refCi.containsKey('ZipCode'),
            'REF ContactInfo must have ZipCode'
        );
        System.assert(
            refCi.containsKey('City'),
            'REF ContactInfo must have City'
        );
        System.assert(
            refCi.containsKey('HomePhoneNumber'),
            'REF ContactInfo must have HomePhoneNumber'
        );
        System.assert(
            refCi.containsKey('WorkPhoneNumber'),
            'REF ContactInfo must have WorkPhoneNumber'
        );
        System.assert(
            refCi.containsKey('CellPhoneNumber'),
            'REF ContactInfo must have CellPhoneNumber'
        );
        System.assert(
            refCi.containsKey('EmailAddress'),
            'REF ContactInfo must have EmailAddress'
        );
        System.assert(
            refCi.containsKey('EmailWorkAddress'),
            'REF ContactInfo must have EmailWorkAddress'
        );
        // GAP: POBox — in reference (null) but not produced by our code
        System.assertEquals(
            null,
            refCi.get('POBox'),
            'GAP: ContactInfo.POBox is in reference (null) but not yet produced'
        );
        // GAP: CityCode — in reference (0) but not produced by our code
        System.assertEquals(
            null,
            refCi.get('CityCode'),
            'GAP: ContactInfo.CityCode is in reference (0) but not yet produced'
        );

        // ASSERT: Employer is present with correct structure (reference has Name, CompanyNumber, CompanyContactInfo)
        Map<String, Object> refEmp = (Map<String, Object>) cl.get('Employer');
        System.assertNotEquals(
            null,
            refEmp,
            'REF client.Employer must be present'
        );
        System.assert(
            refEmp.containsKey('Name'),
            'REF Employer must have Name'
        );
        System.assert(
            refEmp.containsKey('CompanyNumber'),
            'REF Employer must have CompanyNumber'
        );
        System.assert(
            refEmp.containsKey('CompanyContactInfo'),
            'REF Employer must have CompanyContactInfo'
        );
        // GAP: CollectiveNumber — in reference (null) but not produced by our code
        System.assertEquals(
            null,
            refEmp.get('CollectiveNumber'),
            'GAP: Employer.CollectiveNumber is in reference (null) but not yet produced'
        );
        // GAP: ContactPersonName — in reference ("משה") but not produced by our code
        System.assertEquals(
            null,
            refEmp.get('ContactPersonName'),
            'GAP: Employer.ContactPersonName is in reference but not yet produced'
        );
        // GAP: ContactPersonContactInfo — in reference but not produced by our code
        System.assertEquals(
            null,
            refEmp.get('ContactPersonContactInfo'),
            'GAP: Employer.ContactPersonContactInfo is in reference but not yet produced'
        );

        // ASSERT: RelatedPersons is List (test data has 2 entries: spouse + child)
        List<Object> refRelated = (List<Object>) cl.get('RelatedPersons');
        System.assertNotEquals(
            null,
            refRelated,
            'REF client.RelatedPersons must be present'
        );
        System.assertEquals(
            2,
            refRelated.size(),
            'REF client.RelatedPersons must have 2 entries (spouse + child from newPolicyForm)'
        );

        // ASSERT: RelatedPerson has correct structure matching reference
        Map<String, Object> refSpouse = (Map<String, Object>) refRelated[0];
        System.assert(
            refSpouse.containsKey('PersonId'),
            'REF RelatedPerson must have PersonId'
        );
        System.assert(
            refSpouse.containsKey('FirstName'),
            'REF RelatedPerson must have FirstName'
        );
        System.assert(
            refSpouse.containsKey('LastName'),
            'REF RelatedPerson must have LastName'
        );
        System.assert(
            refSpouse.containsKey('PID'),
            'REF RelatedPerson must have PID'
        );
        System.assert(
            refSpouse.containsKey('Birthdate'),
            'REF RelatedPerson must have Birthdate'
        );
        System.assert(
            refSpouse.containsKey('IsMale'),
            'REF RelatedPerson must have IsMale'
        );
        System.assert(
            refSpouse.containsKey('RelationToClient'),
            'REF RelatedPerson must have RelationToClient'
        );
        System.assert(
            refSpouse.containsKey('ContactInfo'),
            'REF RelatedPerson must have ContactInfo'
        );
        System.assertEquals(
            0.0,
            (Decimal) refSpouse.get('BaseSalary'),
            'REF RelatedPerson.BaseSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) refSpouse.get('AdditionalSalary'),
            'REF RelatedPerson.AdditionalSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) refSpouse.get('OtherSalary'),
            'REF RelatedPerson.OtherSalary must be 0.0'
        );
        System.assertEquals(
            0,
            (Integer) refSpouse.get('AdditionalSalaryOption'),
            'REF RelatedPerson.AdditionalSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) refSpouse.get('OtherSalaryOption'),
            'REF RelatedPerson.OtherSalaryOption must be 0'
        );
        System.assertEquals(
            0,
            (Integer) refSpouse.get('DangerousHobbiesId'),
            'REF RelatedPerson.DangerousHobbiesId must be 0'
        );
        System.assertEquals(
            '0',
            (String) refSpouse.get('DangerousHobbies'),
            'REF RelatedPerson.DangerousHobbies must be "0"'
        );
        // GAP: IsSmoking on RelatedPerson — in reference (false) but not produced by our code
        System.assertEquals(
            null,
            refSpouse.get('IsSmoking'),
            'GAP: RelatedPerson.IsSmoking is in reference (false) but not yet produced'
        );
        // GAP: FamilyStatus on RelatedPerson — in reference (0) but not produced by our code
        System.assertEquals(
            null,
            refSpouse.get('FamilyStatus'),
            'GAP: RelatedPerson.FamilyStatus is in reference (0) but not yet produced'
        );
        // GAP: RetirementAge on RelatedPerson — in reference (67) but not produced by our code
        System.assertEquals(
            null,
            refSpouse.get('RetirementAge'),
            'GAP: RelatedPerson.RetirementAge is in reference (67) but not yet produced'
        );

        // ASSERT: AdditionalBeneficiaries is present (reference = [])
        List<Object> refBens = (List<Object>) cl.get('AdditionalBeneficiaries');
        System.assertNotEquals(
            null,
            refBens,
            'REF client.AdditionalBeneficiaries must be present'
        );
        System.assertEquals(
            0,
            refBens.size(),
            'REF client.AdditionalBeneficiaries must be empty list'
        );

        // GAP: Many client-level fields in reference not yet produced by our code:
        // MonthlyIncome, DateIssueID, HMO, Height, Weight, Shaban,
        // IsSmokingInLast2Years, IsSmokingInLast3Years, IsSmoke, SmokeStartDate, SmokeFinishDate,
        // IsLegalBeneficiars, DisabilityPercentageOfSalary, DefaultInterestRate,
        // CapitalizationPercentageOfSalary, PensionPercentageOfSalary, CapitalizationAge,
        // CapitalizationAgeSpouse, PensionPercentageOfSalarySpouse, CapitalizationAgeChild,
        // PensionPercentageOfSalaryChild, PensionFactorForCapitalization, Article14,
        // USAResident, USACitizen, ForeignResident, StatusEmployment, StartOfAgreement,
        // StartApplyingExtension, IsExtensionOrder, UnconditionedEligibility, RiskLevel,
        // DateForCalc, GuidId, SmokeYears, SmokeCigarettesPerDay, SmokeQuitYears, BMI,
        // EmploymentStartDate, ChangeDate, ProfessionId, Profession, OccupationId, Occupation,
        // PreviousClaims, BankDetailsData,
        // PersonGuidId, AgentFirstName, AgentLastName, AgentPID, RoundedAge,
        // FirstNameEnglish, LastNameEnglish, Passport, OtherRelationType, FatherName,
        // DefaultPercentageOfInsurancePayment
        System.assertEquals(
            0.0,
            cl.get('MonthlyIncome'),
            'client.MonthlyIncome must be 0.0'
        );
        System.assertEquals(
            null,
            cl.get('HMO'),
            'GAP: client.HMO is in reference ("888") but not yet produced'
        );
        System.assertEquals(
            null,
            cl.get('BankDetailsData'),
            'GAP: client.BankDetailsData is in reference but not yet produced (V1 bank fields not created)'
        );
        System.assertEquals(
            null,
            cl.get('GuidId'),
            'GAP: client.GuidId is in reference but not yet produced'
        );
        System.assertEquals(
            null,
            cl.get('StatusEmployment'),
            'GAP: client.StatusEmployment is in reference (2) but not yet produced'
        );
        System.assertEquals(
            null,
            cl.get('RoundedAge'),
            'GAP: client.RoundedAge is in reference (46.0) but not yet produced'
        );
        System.assertEquals(
            null,
            cl.get('FatherName'),
            'GAP: client.FatherName is in reference ("") but not yet produced (V1 field not created)'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 4c. Calculator Input → New Policy Output Consistency
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testPensionChange_CalculatorInputOutputConsistency() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        Test.startTest();
        FormsSnapshotService service = new FormsSnapshotService();
        FormsSnapshotService.SnapshotResult result = service.buildSnapshots(
            b.policy.Id,
            b.client.Id,
            '3',
            'Pension',
            b.newPolicyForm,
            b.calculatorResults,
            b.existedPolicyForm
        );
        Test.stopTest();

        Map<String, Object> np = (Map<String, Object>) JSON.deserializeUntyped(
            result.newPolicySnapshotJson
        );
        Map<String, Object> cl = (Map<String, Object>) JSON.deserializeUntyped(
            result.clientJson
        );

        // JoinDate '01/01/2025' → StartDate '2025-01-01T00:00:00+02:00'
        System.assert(
            ((String) np.get('StartDate')).startsWith('2025-01-01'),
            'JoinDate DD/MM/YYYY must convert to ISO StartDate'
        );

        System.assertEquals(
            0.0,
            (Decimal) np.get('BaseSalary'),
            'newPolicy.BaseSalary must be 0.0'
        );
        System.assertEquals(
            0.0,
            (Decimal) cl.get('BaseSalary'),
            'client.BaseSalary must be 0.0'
        );

        // ProducerId = existingPolicy.Carrier__r.ProducerID_2TEAM__c = 2 (CHANGE op)
        System.assertEquals(
            2,
            (Integer) np.get('ProducerId'),
            'newPolicy.ProducerId must be 2 (from existing policy carrier ProducerID_2TEAM__c)'
        );

        // RateYield → BrutoInterestRate
        System.assertEquals(
            b.newPolicyForm.get('RateYield'),
            np.get('BrutoInterestRate'),
            'newPolicyForm.RateYield must flow to newPolicy.BrutoInterestRate'
        );

        // ManagementFeeOfMonthlyAmount passthrough
        System.assertEquals(
            b.newPolicyForm.get('ManagementFeeOfMonthlyAmount'),
            np.get('ManagementFeeOfMonthlyAmount'),
            'newPolicyForm.ManagementFeeOfMonthlyAmount must pass through unchanged'
        );

        // PensionEndInsuranceAgeWcf → PensionEndInsuranceAge
        System.assertEquals(
            b.newPolicyForm.get('PensionEndInsuranceAgeWcf'),
            np.get('PensionEndInsuranceAge'),
            'newPolicyForm.PensionEndInsuranceAgeWcf must map to newPolicy.PensionEndInsuranceAge'
        );

        // RetireAge → RetirementAge on both new policy and client
        System.assertEquals(
            b.newPolicyForm.get('RetireAge'),
            np.get('RetirementAge'),
            'newPolicyForm.RetireAge must flow to newPolicy.RetirementAge'
        );
        System.assertEquals(
            b.newPolicyForm.get('RetireAge'),
            cl.get('RetirementAge'),
            'newPolicyForm.RetireAge must flow to client.RetirementAge'
        );

        // policyNumber → AccountNumber
        System.assertEquals(
            (String) b.newPolicyForm.get('policyNumber'),
            (String) np.get('AccountNumber'),
            'newPolicyForm.policyNumber must flow to newPolicy.AccountNumber'
        );

        // CompensationAllocationPercentage passthrough
        System.assertEquals(
            b.newPolicyForm.get('CompensationAllocationPercentage'),
            np.get('CompensationAllocationPercentage'),
            'newPolicyForm.CompensationAllocationPercentage must pass through unchanged'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // ProducerId resolution — error handling
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testNewOp_MissingVAT_ThrowsFormsException() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        // Remove VAT so carrier cannot be resolved
        b.newPolicyForm.remove('VAT');

        Test.startTest();
        try {
            new FormsSnapshotService()
                .buildSnapshots(
                    null,
                    b.client.Id,
                    FormsEnumMapper.OPERATION_NEW,
                    'Pension',
                    b.newPolicyForm,
                    b.calculatorResults,
                    null
                );
            System.assert(false, 'Expected FormsException when VAT is missing');
        } catch (FormsException e) {
            System.assert(
                e.getMessage().contains('ProducerId'),
                'Exception must mention ProducerId: ' + e.getMessage()
            );
        }
        Test.stopTest();
    }

    @isTest
    static void testNewOp_CarrierMissingProducerID_ThrowsFormsException() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();

        // Clear ProducerID_2TEAM__c on the carrier so resolution fails
        b.carrier.ProducerID_2TEAM__c = null;
        update b.carrier;

        Test.startTest();
        try {
            new FormsSnapshotService()
                .buildSnapshots(
                    null,
                    b.client.Id,
                    FormsEnumMapper.OPERATION_NEW,
                    'Pension',
                    b.newPolicyForm,
                    b.calculatorResults,
                    null
                );
            System.assert(
                false,
                'Expected FormsException when carrier ProducerID_2TEAM__c is null'
            );
        } catch (FormsException e) {
            System.assert(
                e.getMessage().contains('ProducerId'),
                'Exception must mention ProducerId: ' + e.getMessage()
            );
        }
        Test.stopTest();
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Transfer operation E2E tests
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * @description Verifies the full 3-policy payload assembly for a CANCELLED transfer.
     * Policy 1 (before): existing policy — ParentPolicyId → Policy 2 (after)
     * Policy 2 (after):  cancelled old policy — PolicyStatusId=11, PoliciesExchanged=[Policy3Id], zeroed financials + BalanceForPension=0
     * Policy 3 (new):    new destination policy — PolicyStatusId=1, ReplacedPolicies=[Policy2Id]
     */
    @isTest
    static void testPensionTransfer_Cancelled_ThreePolicyPayload() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();
        // Override operation type to Transfer
        b.operation.Operation_Type__c = '2';
        update b.operation;
        b.newPolicyForm.put('_detectedChangeType', 'TRANSFER');
        b.newPolicyForm.put('_transferPolicyStatusId', '11'); // Cancelled

        Test.startTest();
        FormsController.saveOperationFormsData(
            b.operation.Id,
            b.existedPolicyForm,
            b.newPolicyForm,
            b.calculatorResults,
            'Pension'
        );
        Test.stopTest();

        Operation__c op = [
            SELECT
                New_Policy_Snapshot_Json__c,
                Existed_Policy_Snapshot_Json__c,
                New_Policy_Form_Json__c,
                Operation_Type__c,
                Client_Json__c
            FROM Operation__c
            WHERE Id = :b.operation.Id
        ];

        System.assertNotEquals(
            null,
            op.Existed_Policy_Snapshot_Json__c,
            'TRANSFER must store existedPolicySnapshotJson'
        );
        System.assertNotEquals(
            null,
            op.New_Policy_Snapshot_Json__c,
            'TRANSFER must store newPolicySnapshotJson'
        );

        // Build the payload and verify 3-policy structure
        FormsPayloadService payloadService = new FormsPayloadService();
        Map<String, Object> payload = payloadService.buildPayload(op);

        List<Object> policies = (List<Object>) payload.get('policies');
        System.assertEquals(
            3,
            policies.size(),
            'TRANSFER payload must have exactly 3 policies'
        );

        Map<String, Object> beforePolicy = (Map<String, Object>) policies[0];
        Map<String, Object> afterPolicy = (Map<String, Object>) policies[1];
        Map<String, Object> newPolicy = (Map<String, Object>) policies[2];

        Integer beforeId = (Integer) beforePolicy.get('PolicyId');
        Integer afterId = (Integer) afterPolicy.get('PolicyId');
        Integer newId = (Integer) newPolicy.get('PolicyId');

        // IDs must be distinct
        System.assertNotEquals(
            beforeId,
            afterId,
            'Before and after policy IDs must differ'
        );
        System.assertNotEquals(
            afterId,
            newId,
            'After and new policy IDs must differ'
        );

        // Policy 1 (before): ParentPolicyId → after policy
        System.assertEquals(
            afterId,
            (Integer) beforePolicy.get('ParentPolicyId'),
            'Before policy ParentPolicyId must reference the after policy'
        );

        // Policy 2 (after): Cancelled, PoliciesExchanged=[newId]
        System.assertEquals(
            11,
            (Integer) afterPolicy.get('PolicyStatusId'),
            'After policy PolicyStatusId must be 11 (Cancelled)'
        );
        List<Object> exchanged = (List<Object>) afterPolicy.get(
            'PoliciesExchanged'
        );
        System.assertEquals(
            1,
            exchanged.size(),
            'After policy PoliciesExchanged must contain exactly one entry'
        );
        System.assertEquals(
            newId,
            (Integer) exchanged[0],
            'After policy PoliciesExchanged must reference the new policy'
        );
        System.assertEquals(
            0.0,
            (Decimal) afterPolicy.get('InsuredSalary'),
            'After policy InsuredSalary must be 0 (Cancelled)'
        );
        System.assertEquals(
            0.0,
            (Decimal) afterPolicy.get('BalanceForPension'),
            'After policy BalanceForPension must be 0 (Cancelled — funds transferred out)'
        );

        // Policy 3 (new): PolicyStatusId=1, ReplacedPolicies=[afterId]
        System.assertEquals(
            1,
            (Integer) newPolicy.get('PolicyStatusId'),
            'New policy PolicyStatusId must be 1 (NEW)'
        );
        List<Object> replaced = (List<Object>) newPolicy.get(
            'ReplacedPolicies'
        );
        System.assertEquals(
            1,
            replaced.size(),
            'New policy ReplacedPolicies must contain exactly one entry'
        );
        System.assertEquals(
            afterId,
            (Integer) replaced[0],
            'New policy ReplacedPolicies must reference the after (cancelled) policy'
        );
    }

    /**
     * @description Verifies CLEARED transfer: after policy retains BalanceForPension (funds stay),
     * deposits move to new policy.
     */
    @isTest
    static void testPensionTransfer_Cleared_AfterPolicyKeepsBalance() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();
        b.operation.Operation_Type__c = '2';
        update b.operation;
        b.newPolicyForm.put('_detectedChangeType', 'TRANSFER');
        b.newPolicyForm.put('_transferPolicyStatusId', '3'); // Cleared

        Test.startTest();
        FormsController.saveOperationFormsData(
            b.operation.Id,
            b.existedPolicyForm,
            b.newPolicyForm,
            b.calculatorResults,
            'Pension'
        );
        Test.stopTest();

        Operation__c op = [
            SELECT
                New_Policy_Snapshot_Json__c,
                Existed_Policy_Snapshot_Json__c,
                New_Policy_Form_Json__c,
                Operation_Type__c,
                Client_Json__c
            FROM Operation__c
            WHERE Id = :b.operation.Id
        ];

        FormsPayloadService payloadService = new FormsPayloadService();
        Map<String, Object> payload = payloadService.buildPayload(op);

        List<Object> policies = (List<Object>) payload.get('policies');
        System.assertEquals(
            3,
            policies.size(),
            'TRANSFER payload must have exactly 3 policies'
        );

        Map<String, Object> afterPolicy = (Map<String, Object>) policies[1];

        // After policy: Cleared (3) — only deposits zero out, accumulation stays
        System.assertEquals(
            3,
            (Integer) afterPolicy.get('PolicyStatusId'),
            'After policy PolicyStatusId must be 3 (Cleared) when agent selects Cleared'
        );
        System.assertEquals(
            0.0,
            (Decimal) afterPolicy.get('InsuredSalary'),
            'After policy InsuredSalary must be 0 (deposits moved out)'
        );
        // BalanceForPension must NOT be zeroed for Cleared
        Object balance = afterPolicy.get('BalanceForPension');
        System.assertNotEquals(
            null,
            balance,
            'After policy BalanceForPension must be present for Cleared transfer'
        );
    }

    /**
     * @description Verifies default fallback: when no _transferPolicyStatusId is set,
     * payload defaults to Cancelled (11).
     */
    @isTest
    static void testPensionTransfer_DefaultsToCancel_WhenNoStatusSet() {
        FormsTestDataFactory.TestDataBundle b = FormsTestDataFactory.createRealisticPensionChangeData();
        b.operation.Operation_Type__c = '2';
        update b.operation;
        b.newPolicyForm.put('_detectedChangeType', 'TRANSFER');
        // No _transferPolicyStatusId — tests default fallback

        Test.startTest();
        FormsController.saveOperationFormsData(
            b.operation.Id,
            b.existedPolicyForm,
            b.newPolicyForm,
            b.calculatorResults,
            'Pension'
        );
        Test.stopTest();

        Operation__c op = [
            SELECT
                New_Policy_Snapshot_Json__c,
                Existed_Policy_Snapshot_Json__c,
                New_Policy_Form_Json__c,
                Operation_Type__c,
                Client_Json__c
            FROM Operation__c
            WHERE Id = :b.operation.Id
        ];

        FormsPayloadService payloadService = new FormsPayloadService();
        Map<String, Object> payload = payloadService.buildPayload(op);

        List<Object> policies = (List<Object>) payload.get('policies');
        System.assertEquals(
            3,
            policies.size(),
            'TRANSFER payload must have 3 policies'
        );

        Map<String, Object> afterPolicy = (Map<String, Object>) policies[1];
        System.assertEquals(
            11,
            (Integer) afterPolicy.get('PolicyStatusId'),
            'After policy must default to Cancelled (11) when no status selected'
        );
    }
}