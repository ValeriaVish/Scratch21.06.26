/**
 * @description Test data factory for Forms feature tests
 */
@isTest
public class FormsTestDataFactory {
    /**
     * @description Holds all records created for a realistic Pension CHANGE E2E test.
     * Values mirror the actual scratch org records used to design the tests:
     *   Contact:  003Q100000WQPy2IAH  (רז נהוראי אורן)
     *   Policy:   a0bQ1000005Rq2rIAC  (Pension_Fund, carrier מור גמל ופנסיה בע"מ)
     */
    public class TestDataBundle {
        public Contact client;
        public Contact spouse;
        public Account employer;
        public Account carrier;
        public Agent_Number__c agent;
        public Life_Policy__c policy;
        public Policy_Coverage__c coverage;
        public Operation__c operation;
        public Map<String, Object> newPolicyForm;
        public Map<String, Object> existedPolicyForm;
        public Map<String, Object> calculatorResults;
    }

    /**
     * @description Create a full, realistic Pension CHANGE test data bundle.
     *
     * All field values are derived from the actual scratch org records so that
     * the E2E tests exercise real-world data paths.
     *
     * Key known issues surfaced by this data:
     * - Marital_Status__c stores API value '2' (= Married) but FormsEnumMapper
     *   maps labels ('Married', 'Single', etc.) → mapFamilyStatus('2') returns
     *   default 4 (Single). This is a known mapper bug to fix separately.
     * - Smoker_Mandatory__c stores API value '2' (not smoking) but
     *   mapSmokerToIsSmoking() checks for 'Yes'/'כן'/'true' → returns false
     *   correctly for '2', but would also return false for '1' (smoking) — bug.
     *
     * @return TestDataBundle with all records and calculator maps
     */
    public static TestDataBundle createRealisticPensionChangeData() {
        TestDataBundle bundle = new TestDataBundle();

        Id householdRTId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();
        Id clientRTId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();
        Id pensionRTId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Pension_Fund')
            .getRecordTypeId();

        // ── Carrier (Insurance_Companies RT, ProducerID_2TEAM__c '2') ────────────
        Id carrierRTId;
        Map<String, Schema.RecordTypeInfo> acctRTMap = SObjectType.Account.getRecordTypeInfosByDeveloperName();
        if (acctRTMap.containsKey('Insurance_Companies')) {
            carrierRTId = acctRTMap.get('Insurance_Companies')
                .getRecordTypeId();
        } else if (acctRTMap.containsKey('Carrier')) {
            carrierRTId = acctRTMap.get('Carrier').getRecordTypeId();
        }
        bundle.carrier = new Account(
            Name = 'מור גמל ופנסיה בע"מ',
            RecordTypeId = carrierRTId,
            ProducerID_2TEAM__c = '2',
            Carrier_Email__c = 'test@carrier.com',
            Mobile_Phone__c = '0500000000',
            Vat_Number__c = '123456789'
        );
        insert bundle.carrier;

        // ── Employer Account ──────────────────────────────────────────────────
        Id employerRTId = acctRTMap.containsKey('Employer')
            ? acctRTMap.get('Employer').getRecordTypeId()
            : null;
        bundle.employer = new Account(
            Name = 'אורן',
            RecordTypeId = employerRTId,
            National_ID__c = '0000000312532369',
            BillingStreet = 'רחוב הרצל',
            BillingCity = 'תל אביב',
            BillingPostalCode = '6100000',
            Phone = '03-5551234'
        );
        insert bundle.employer;

        // ── Household Account (required for Family_Member__c.Household__c) ────
        Account household = new Account(
            Name = 'אורן - משק בית',
            RecordTypeId = householdRTId
        );
        insert household;

        // ── Main client Contact ───────────────────────────────────────────────
        // Marital_Status__c = '2' (API value for "Married" per picklist definition)
        // Smoker_Mandatory__c = '2' (API value for "not smoking")
        // Employment_Status__c = 'Employee' → FundStatus 0
        bundle.client = new Contact(
            FirstName = 'רז נהוראי',
            LastName = 'אורן',
            National_ID__c = '312532369',
            Birthdate = Date.newInstance(2009, 2, 1),
            Gender__c = '1',
            RecordTypeId = clientRTId,
            Household__c = household.Id,
            AccountId = bundle.employer.Id,
            MailingStreet = 'רחוב הנביאים',
            House_Number__c = 12,
            MailingCity = 'nizan',
            MailingPostalCode = '7928700',
            Phone = '03-6661234',
            MobilePhone = '0547775484',
            Email = 'itamar@productive.co.il',
            Marital_Status__c = '2',
            Smoker_Mandatory__c = '2',
            Employment_Status__c = 'Employee'
        );
        insert bundle.client;

        // ── Spouse Contact ────────────────────────────────────────────────────
        // Linked to the policy via Secondary_Insured__c so getCalculationFormData can
        // return spouse fields (SpouseFirstName, SpouseBirthDate etc.) to the LWC.
        // The LWC then places the spouse in RelatedPersons and passes it through
        // the form — the Forms module reads from newPolicyForm.RelatedPersons, not SF.
        bundle.spouse = new Contact(
            FirstName = 'שירה',
            LastName = 'אורן',
            National_ID__c = '200000001',
            Birthdate = Date.newInstance(1985, 6, 15),
            Gender__c = '2',
            RecordTypeId = clientRTId,
            Household__c = household.Id,
            AccountId = bundle.employer.Id,
            MailingCity = 'nizan',
            MobilePhone = '0521234567',
            Email = 'shira.oren@example.com'
        );
        insert bundle.spouse;

        // ── Profit Center Account (Agency RT, required by flows on Agent_Number__c
        //    and Life_Policy__c insert) ─────────────────────────────────────────
        Id agencyRTId = acctRTMap.containsKey('Agency')
            ? acctRTMap.get('Agency').getRecordTypeId()
            : null;
        Account profitCenter = new Account(
            Name = 'Test Profit Center',
            RecordTypeId = agencyRTId,
            Mobile_Phone__c = '0500000000'
        );
        insert profitCenter;

        // ── Agent_Number__c ───────────────────────────────────────────────────
        bundle.agent = new Agent_Number__c(
            Agent_Number_in_the_Insure__c = '123123123123',
            Insurance_Company__c = bundle.carrier.Id,
            Profit_Center__c = profitCenter.Id
        );
        insert bundle.agent;

        // ── Life_Policy__c (Pension_Fund) ─────────────────────────────────────
        // Total_Management_Fee_Rate_from_Savings__c = 0.22 (stored as 0.22%)
        // → ManagementFeeOfAccumulatedAmount in new policy = 0.22 / 100 = 0.0022
        // Total_Employer_Deposit_Nat_Ins_Savings__c = 6.5 (stored as 6.5%)
        // → EmployerAllocationPercentage in new policy = 6.5 / 100 = 0.065
        // Total_Employee_Deposit_Parent_Savings__c = 6.0 (stored as 6.0%)
        // → EmployeeAllocationPercentage in new policy = 6.0 / 100 = 0.06
        // Insurance_Company__c and Profit_Center__c required by org flow on insert
        bundle.policy = new Life_Policy__c(
            RecordTypeId = pensionRTId,
            Insured_Person__c = bundle.client.Id,
            Secondary_Insured__c = bundle.spouse.Id,
            Carrier__c = bundle.carrier.Id,
            Agent_Number__c = bundle.agent.Id,
            Insurance_Company__c = bundle.carrier.Id,
            Profit_Center__c = profitCenter.Id,
            Policy_Number__c = '312532369',
            First_Joining_Date__c = Date.newInstance(2025, 1, 1),
            Insured_Salary__c = 10111,
            Retirement_Age__c = 67,
            Total_Accumulation__c = 71521.31,
            Total_Management_Fee__c = 42.19,
            Total_Management_Fee_Rate_from_Savings__c = 0.22,
            Total_Employer_Deposit_Nat_Ins_Savings__c = 6.5,
            Total_Employee_Deposit_Parent_Savings__c = 6.0,
            Deposit_Amount__c = 1000,
            Old_Age_Pension_Amount__c = 13650.94,
            Premium__c = 1000,
            Fund_Type__c = '2',
            Effective_Date_Temporary_Risk__c = null,
            Expiration_Date_Temporary_Risk__c = null
        );
        insert bundle.policy;

        // ── Policy_Coverage__c ────────────────────────────────────────────────
        // Old_Age_Pension_Retirement_Age__c = 67 → PensionEndInsuranceAge in current policy
        // Base_Salary_Disability_Survivors_Cur__c = null → BaseSalary = 0.0 in current policy
        bundle.coverage = new Policy_Coverage__c(
            Life_Policy__c = bundle.policy.Id,
            Contact__c = bundle.client.Id,
            Coverage_Starting_Date__c = Date.newInstance(2025, 8, 31),
            Old_Age_Pension_Retirement_Age__c = 67
        );
        insert bundle.coverage;

        // ── Deposit__c records ────────────────────────────────────────────────
        insert new List<Deposit__c>{
            new Deposit__c(
                Life_Policy__c = bundle.policy.Id,
                Contribution_Type__c = '2', // Employee
                Deposit_Percentage_Per__c = 6.0
            ),
            new Deposit__c(
                Life_Policy__c = bundle.policy.Id,
                Contribution_Type__c = '3', // Employer
                Deposit_Percentage_Per__c = 6.5
            ),
            new Deposit__c(
                Life_Policy__c = bundle.policy.Id,
                Contribution_Type__c = '1', // Severance
                Deposit_Percentage_Per__c = 6.0
            )
        };

        // ── Operation__c (type '3' = Change) ─────────────────────────────────
        bundle.operation = new Operation__c(
            Insured_Person__c = bundle.client.Id,
            Life_Policy__c = bundle.policy.Id,
            Operation_Type__c = '3',
            Status__c = 'New'
        );
        insert bundle.operation;

        // ── Existed Policy Form Data (mirrors what pensionCalculatorForm.js sends for the existing policy) ──
        // PolicyStatus '1' = Active (SF Policy_Status__c picklist value)
        // This is what the LWC passes when the original policy is active.
        bundle.existedPolicyForm = new Map<String, Object>{
            'PolicyStatus' => '1',
            'SalaryCode' => '0',
            'Salary' => 10111.0,
            'InsuranceRoute' => '101',
            'MixPlans' => new List<Object>(),
            'ManagementFeeOfMonthlyAmount' => 42.19,
            'ManagementFeeOfAccumulatedAmount' => 0.0005,
            'EmployerAllocationPercentage' => 6.5,
            'EmployeeAllocationPercentage' => 6.0,
            'CompensationAllocationPercentage' => 0.0
        };

        // ── New Policy Form Data (mirrors what pensionCalculatorForm.js sends) ──
        // KerenNo: pension fund identifier (e.g. '170' for כלל פנסיה מקיפה) — NOT an SF ID
        // VAT: carrier VAT number, used by FormsSnapshotService to resolve ProducerId for NEW ops
        // JoinDate: DD/MM/YYYY format (LWC sends this format)
        // Salary: matches Insured_Salary__c on the policy
        // ManagementFeeOfMonthlyAmount: from form input (not from SF field)
        // RelatedPersons: mirrors what pratCalculator.js builds from Secondary_Insured__r
        //   and Family_Member__c before passing to pensionCalculatorForm. The agent sees
        //   and may edit these before submitting — they are the single source of truth.
        bundle.newPolicyForm = new Map<String, Object>{
            'KerenNo' => '170',
            'VAT' => bundle.carrier.Vat_Number__c,
            'policyNumber' => '312532369-NEW',
            'JoinDate' => '01/01/2025',
            'SalaryCode' => '0',
            'InsuranceRoute' => '108',
            'Salary' => 10111.0,
            'RetireAge' => 67,
            'EmployeeAllocationPercentage' => 0.06,
            'EmployerAllocationPercentage' => 0.065,
            'CompensationAllocationPercentage' => 0.0833,
            'BalanceForPension' => 0.0,
            'RateYield' => 0.0438,
            'ManagementFeeOfMonthlyAmount' => 1.0,
            'ManagementFeeOfAccumulatedAmount' => 0.0022,
            'PensionEndInsuranceAgeWcf' => 67,
            'RelatedPersons' => new List<Object>{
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
        };

        // ── Calculator Results (mirrors what 2Team engine API returns) ────────
        bundle.calculatorResults = new Map<String, Object>{
            'insuredSalary' => 10111,
            'futureValueEmployee' => 1500000,
            'predictedAllowance' => 13650.94,
            'pensionForRelatives' => 4550.31,
            'pensionForAlmana' => 3185.22,
            'pensionForOrphan' => 1365.09,
            'hCoff' => 198.76,
            'totalPidion' => 1420000.0
        };

        return bundle;
    }
    /**
     * @description Create test client with family relationships
     * @return Contact Main client contact
     */
    public static Contact createClientWithFamily() {
        return createClientWithFamily('Employee');
    }

    /**
     * @description Create test client with family relationships and specified employment status
     * @param employmentStatus Employment_Status__c value
     * @return Contact Main client contact
     */
    public static Contact createClientWithFamily(String employmentStatus) {
        // Get record type IDs
        Id householdRTId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();
        Id clientRTId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();

        // Create household account
        Account household = new Account(
            Name = 'Test Household',
            RecordTypeId = householdRTId
        );
        insert household;

        // Create main client
        Contact client = new Contact(
            FirstName = 'Test',
            LastName = 'Client',
            National_ID__c = '123456789',
            Birthdate = Date.newInstance(1980, 1, 1),
            Gender__c = '1',
            RecordTypeId = clientRTId,
            Household__c = household.Id,
            AccountId = household.Id,
            MailingStreet = 'Test Street',
            MailingCity = 'Tel Aviv',
            MailingPostalCode = '12345',
            House_Number__c = 10,
            Phone = '0501234567',
            Email = 'test@test.com',
            Employment_Status__c = employmentStatus
        );
        insert client;

        // Create spouse
        Contact spouse = new Contact(
            FirstName = 'Spouse',
            LastName = 'Client',
            National_ID__c = '987654321',
            Birthdate = Date.newInstance(1982, 6, 15),
            Gender__c = '2',
            RecordTypeId = clientRTId,
            Household__c = household.Id,
            AccountId = household.Id
        );
        insert spouse;

        // Create family relationship
        Family_Member__c fm = new Family_Member__c(
            Client__c = client.Id,
            Client_Family_Member__c = spouse.Id,
            Last_Name__c = spouse.LastName,
            First_Name__c = spouse.FirstName,
            Relation_Type__c = 'Spouse',
            Household__c = household.Id,
            Phone__c = spouse.Phone
        );
        insert fm;

        return client;
    }

    /**
     * @description Create test Pension policy (no temp risk dates)
     * @param contactId Insured person Contact ID
     * @param carrierId Carrier Account ID
     * @return Life_Policy__c Created policy
     */
    public static Life_Policy__c createPensionPolicy(
        Id contactId,
        Id carrierId
    ) {
        return createPensionPolicy(contactId, carrierId, null, null);
    }

    /**
     * @description Create test Pension policy with optional temp risk dates
     * @param contactId Insured person Contact ID
     * @param carrierId Carrier Account ID
     * @param effectiveDate Effective_Date_Temporary_Risk__c (can be null)
     * @param expirationDate Expiration_Date_Temporary_Risk__c (can be null)
     * @return Life_Policy__c Created policy
     */
    public static Life_Policy__c createPensionPolicy(
        Id contactId,
        Id carrierId,
        Date effectiveDate,
        Date expirationDate
    ) {
        Id pensionRTId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Pension_Fund')
            .getRecordTypeId();

        Life_Policy__c policy = new Life_Policy__c(
            RecordTypeId = pensionRTId,
            Insured_Person__c = contactId,
            Carrier__c = carrierId,
            Policy_Number__c = 'TEST-001',
            First_Joining_Date__c = Date.today().addYears(-5),
            Insured_Salary__c = 15000,
            Retirement_Age__c = 67,
            Total_Accumulation__c = 500000,
            Total_Management_Fee_Rate_from_Deposits__c = 0.03,
            Total_Management_Fee_Rate_from_Savings__c = 0.5, // 0.5% stored as 0.5
            Total_Employer_Deposit_Nat_Ins_Savings__c = 6.5, // 6.5% stored as 6.5
            Total_Employee_Deposit_Parent_Savings__c = 6.0, // 6.0% stored as 6.0
            Effective_Date_Temporary_Risk__c = effectiveDate,
            Expiration_Date_Temporary_Risk__c = expirationDate
        );
        insert policy;

        // Create coverage
        Policy_Coverage__c coverage = new Policy_Coverage__c(
            Life_Policy__c = policy.Id,
            Contact__c = contactId,
            Coverage_Starting_Date__c = Date.today().addYears(-5),
            Old_Age_Pension_Retirement_Age__c = 67
        );
        insert coverage;

        // Create deposits (using Contribution Type)
        List<Deposit__c> deposits = new List<Deposit__c>{
            new Deposit__c(
                Life_Policy__c = policy.Id,
                Contribution_Type__c = '2', // Employee Contributions
                Deposit_Percentage_Per__c = 6.0
            ),
            new Deposit__c(
                Life_Policy__c = policy.Id,
                Contribution_Type__c = '3', // Employer Contributions
                Deposit_Percentage_Per__c = 6.5
            ),
            new Deposit__c(
                Life_Policy__c = policy.Id,
                Contribution_Type__c = '1', // Severance Pay
                Deposit_Percentage_Per__c = 8.33
            )
        };
        insert deposits;

        return policy;
    }

    /**
     * @description Create test carrier
     * @return Account Carrier account
     */
    public static Account createCarrier() {
        // Try to get Carrier record type, fall back to Insurance_Companies
        Id carrierRTId;
        Map<String, Schema.RecordTypeInfo> rtMap = SObjectType.Account.getRecordTypeInfosByDeveloperName();

        if (rtMap.containsKey('Carrier')) {
            carrierRTId = rtMap.get('Carrier').getRecordTypeId();
        } else if (rtMap.containsKey('Insurance_Companies')) {
            carrierRTId = rtMap.get('Insurance_Companies').getRecordTypeId();
        }

        Account carrier = new Account(
            Name = 'Test Carrier',
            RecordTypeId = carrierRTId,
            ProducerID_2TEAM__c = '123',
            National_ID__c = '987654321',
            BillingStreet = 'Carrier Street',
            BillingCity = 'Tel Aviv',
            BillingPostalCode = '12345',
            Phone = '035551234',
            Carrier_Email__c = 'test@carrier.com',
            Mobile_Phone__c = '0500000000',
            Vat_Number__c = '123456789'
        );
        insert carrier;
        return carrier;
    }

    /**
     * @description Create test operation
     * @param contactId Contact ID
     * @param policyId Policy ID
     * @param operationType Operation type code
     * @return Operation__c Created operation
     */
    public static Operation__c createOperation(
        Id contactId,
        Id policyId,
        String operationType
    ) {
        Operation__c op = new Operation__c(
            Insured_Person__c = contactId,
            Life_Policy__c = policyId,
            Operation_Type__c = operationType,
            Status__c = 'New'
        );
        insert op;
        return op;
    }

    /**
     * @description Create mock calculator input data
     * @return Map<String, Object> Calculator input data
     */
    public static Map<String, Object> createMockNewPolicyForm() {
        return new Map<String, Object>{
            'KerenNo' => '170',
            'VAT' => '123456789',
            'policyNumber' => 'NEW-001',
            'JoinDate' => '01/01/2025',
            'SalaryCode' => '0',
            'InsuranceRoute' => '108',
            'Salary' => 15000.0,
            'RetireAge' => 67,
            'EmployeeAllocationPercentage' => 0.06,
            'EmployerAllocationPercentage' => 0.065,
            'CompensationAllocationPercentage' => 0.0833,
            'BalanceForPension' => 0.0,
            'RateYield' => 0.0438,
            'ManagementFeeOfMonthlyAmount' => 0.03,
            'ManagementFeeOfAccumulatedAmount' => 0.0005,
            'PensionEndInsuranceAgeWcf' => 67,
            'RelatedPersons' => new List<Object>{
                new Map<String, Object>{
                    'RelationToClient' => '1',
                    'FirstName' => 'Test',
                    'LastName' => 'Spouse',
                    'Birthdate' => '1985-06-15',
                    'isMale' => false,
                    'Pid' => '987654321'
                }
            }
        };
    }

    /**
     * @description Create mock existed (before-change) policy form data with a given SF policy status.
     * @param sfPolicyStatus SF Policy_Status__c picklist value ('1'=Active, '2'=Frozen, '3'=Canceled, '4'=Temporary Risk)
     * @return Map<String, Object> Existed policy form data
     */
    public static Map<String, Object> createMockExistedPolicyForm(
        String sfPolicyStatus
    ) {
        return new Map<String, Object>{
            'PolicyStatus' => sfPolicyStatus,
            'SalaryCode' => '0',
            'Salary' => 10000.0,
            'InsuranceRoute' => '101',
            'MixPlans' => new List<Object>()
        };
    }

    /**
     * @description Create mock calculator results data
     * @return Map<String, Object> Calculator results data
     */
    public static Map<String, Object> createMockCalculatorResults() {
        return new Map<String, Object>{
            'insuredSalary' => 15000,
            'futureValueEmployee' => 2500000,
            'predictedAllowance' => 8500,
            // Pension allowance fields
            'pensionForRelatives' => 1000.0,
            'pensionForAlmana' => 2000.0,
            'pensionForOrphan' => 500.0,
            'hCoff' => 198.76,
            'totalPidion' => 2590289.84
        };
    }

    /**
     * @description Create test Risk policy
     * @param contactId Insured person Contact ID
     * @param carrierId Carrier Account ID
     * @return Life_Policy__c Created policy
     */
    public static Life_Policy__c createRiskPolicy(Id contactId, Id carrierId) {
        Id riskRTId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Risk')
            .getRecordTypeId();

        Life_Policy__c policy = new Life_Policy__c(
            RecordTypeId = riskRTId,
            Insured_Person__c = contactId,
            Carrier__c = carrierId,
            Policy_Number__c = 'RISK-001',
            First_Joining_Date__c = Date.today().addYears(-2),
            Insured_Salary__c = 15000,
            Retirement_Age__c = 67
        );
        insert policy;

        Policy_Coverage__c coverage = new Policy_Coverage__c(
            Life_Policy__c = policy.Id,
            Contact__c = contactId,
            Coverage_Starting_Date__c = Date.today().addYears(-2),
            Medical_Addition_In_Percentages_Per__c = 0.0,
            Professional_Addition_Rate_Per__c = 0.0
        );
        insert coverage;

        return policy;
    }
}