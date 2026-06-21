@isTest
private class ElementaryPratBuilderTest {
    // ─────────────────────────────────────────────────────────────────────────
    // getRecordTypeName
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getRecordTypeName_mandatory() {
        System.assertEquals(
            'Mandatory_Only',
            ElementaryPratBuilder.getRecordTypeName('039999')
        );
        System.assertEquals(
            'Mandatory_Only',
            ElementaryPratBuilder.getRecordTypeName('39XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_comprehensive() {
        System.assertEquals(
            'Comprehensive_Only',
            ElementaryPratBuilder.getRecordTypeName('07XXXX')
        );
        System.assertEquals(
            'Comprehensive_Only',
            ElementaryPratBuilder.getRecordTypeName('73XXXX')
        );
        System.assertEquals(
            'Comprehensive_Only',
            ElementaryPratBuilder.getRecordTypeName('71XXXX')
        );
        System.assertEquals(
            'Comprehensive_Only',
            ElementaryPratBuilder.getRecordTypeName('74XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_home() {
        System.assertEquals(
            'Structure_and_Contents',
            ElementaryPratBuilder.getRecordTypeName('01XXXX')
        );
        System.assertEquals(
            'Structure_and_Contents',
            ElementaryPratBuilder.getRecordTypeName('12XXXX')
        );
        System.assertEquals(
            'Structure_and_Contents',
            ElementaryPratBuilder.getRecordTypeName('20XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_business() {
        System.assertEquals(
            'Business',
            ElementaryPratBuilder.getRecordTypeName('04XXXX')
        );
        System.assertEquals(
            'Business',
            ElementaryPratBuilder.getRecordTypeName('40XXXX')
        );
        System.assertEquals(
            'Business',
            ElementaryPratBuilder.getRecordTypeName('41XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_professional_liability() {
        System.assertEquals(
            'Professional_Liability',
            ElementaryPratBuilder.getRecordTypeName('05XXXX')
        );
        System.assertEquals(
            'Professional_Liability',
            ElementaryPratBuilder.getRecordTypeName('85XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_employers_liability() {
        System.assertEquals(
            'Employers_Liability',
            ElementaryPratBuilder.getRecordTypeName('06XXXX')
        );
        System.assertEquals(
            'Employers_Liability',
            ElementaryPratBuilder.getRecordTypeName('67XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_contractors() {
        System.assertEquals(
            'Contractors',
            ElementaryPratBuilder.getRecordTypeName('08XXXX')
        );
        System.assertEquals(
            'Contractors',
            ElementaryPratBuilder.getRecordTypeName('86XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_fallback() {
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeName(null)
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeName('')
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeName('null')
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeName('99XXXX')
        );
    }

    @isTest
    static void test_getRecordTypeName_short_branch() {
        System.assertEquals(
            'Mandatory_Only',
            ElementaryPratBuilder.getRecordTypeName('03')
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getRecordTypeDevName
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getRecordTypeDevName_all_hebrew_values() {
        System.assertEquals(
            'Mandatory_Only',
            ElementaryPratBuilder.getRecordTypeDevName('רכב חובה')
        );
        System.assertEquals(
            'Comprehensive_Only',
            ElementaryPratBuilder.getRecordTypeDevName('רכב מקיף')
        );
        System.assertEquals(
            'Structure_and_Contents',
            ElementaryPratBuilder.getRecordTypeDevName('דירה')
        );
        System.assertEquals(
            'Business',
            ElementaryPratBuilder.getRecordTypeDevName('עסק')
        );
        System.assertEquals(
            'Professional_Liability',
            ElementaryPratBuilder.getRecordTypeDevName('אחריות מקצועית')
        );
        System.assertEquals(
            'Employers_Liability',
            ElementaryPratBuilder.getRecordTypeDevName('אחריות מעבידים')
        );
        System.assertEquals(
            'Contractors',
            ElementaryPratBuilder.getRecordTypeDevName('קבלנים')
        );
        System.assertEquals(
            'Third_Party_Only',
            ElementaryPratBuilder.getRecordTypeDevName('צד ג')
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeDevName('הנדסי')
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeDevName('מטענים')
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeDevName('נסיעות לחול')
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeDevName('אחר')
        );
    }

    @isTest
    static void test_getRecordTypeDevName_unknown_returns_policy() {
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeDevName(null)
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeDevName('')
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getRecordTypeDevName('unknown type')
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getCompositeRecordTypeName (Task 7 — composite RT from distinct branch set)
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_compositeRecordType_mandatory_plus_comprehensive() {
        // {חובה, מקיף} → Mandatory_and_Comprehensive
        System.assertEquals(
            'Mandatory_and_Comprehensive',
            ElementaryPratBuilder.getCompositeRecordTypeName(
                new Set<String>{ '039999', '079999' }
            )
        );
    }

    @isTest
    static void test_compositeRecordType_single_branch() {
        // Single חובה branch → Mandatory_Only
        System.assertEquals(
            'Mandatory_Only',
            ElementaryPratBuilder.getCompositeRecordTypeName(
                new Set<String>{ '039999' }
            )
        );
        // {מבנה, תכולה} → Structure_and_Contents
        System.assertEquals(
            'Structure_and_Contents',
            ElementaryPratBuilder.getCompositeRecordTypeName(
                new Set<String>{ '012345', '162345' }
            )
        );
    }

    @isTest
    static void test_compositeRecordType_unknown_combo_falls_back_to_policy() {
        // Two KNOWN families that have no composite RT (חובה + מבנה) → Policy
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getCompositeRecordTypeName(
                new Set<String>{ '039999', '012345' }
            )
        );
        // Empty / all-unknown sets → Policy
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getCompositeRecordTypeName(
                new Set<String>{ '999999' }
            )
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getCompositeRecordTypeName(new Set<String>())
        );
        System.assertEquals(
            'Policy',
            ElementaryPratBuilder.getCompositeRecordTypeName(null)
        );
    }

    @isTest
    static void test_resolveFamily_hebrew_record_type_wins_over_numeric_prefix() {
        // Shomera codes רכב חובה as 739 — the same 73x prefix the numeric map
        // claims for רכב מקיף (730). The Hebrew RECORD_TYPE must win so the two
        // branches resolve to DISTINCT families (not both Comprehensive), giving
        // the EP a Mandatory_and_Comprehensive composite RT instead of
        // Comprehensive_Only.
        System.assertEquals(
            'Mandatory',
            ElementaryPratBuilder.resolveFamily('רכב חובה', '739')
        );
        System.assertEquals(
            'Comprehensive',
            ElementaryPratBuilder.resolveFamily('רכב מקיף', '730')
        );
        System.assertEquals(
            'Mandatory_and_Comprehensive',
            ElementaryPratBuilder.compositeRtFromFamilies(
                new Set<String>{ 'Mandatory', 'Comprehensive' }
            )
        );
    }

    @isTest
    static void test_resolveFamily_falls_back_to_numeric_when_hebrew_blank() {
        // No Hebrew type (e.g. a brownfield cover that stores only the code) →
        // the numeric branch prefix is used.
        System.assertEquals(
            'Mandatory',
            ElementaryPratBuilder.resolveFamily(null, '039999')
        );
        System.assertEquals(
            'Comprehensive',
            ElementaryPratBuilder.resolveFamily('', '079999')
        );
        // Documents the numeric-only limitation: code 739 with NO Hebrew type
        // mis-resolves to Comprehensive (only masked when a live חובה row for the
        // same EP re-supplies the Mandatory family).
        System.assertEquals(
            'Comprehensive',
            ElementaryPratBuilder.resolveFamily(null, '739')
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // createPolicy
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_createPolicy_sets_basic_fields() {
        Account carrier = new Account(Name = 'Test Carrier');
        insert carrier;

        Account account = new Account(Name = 'Test Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'Test Contact',
            AccountId = account.Id
        );
        insert contact;

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_O_HESHBON = 'POL-001';
        payload.MISPAR_POLISA_NAKI = 'UNIQ-001';
        payload.SHEM_TOCHNIT = 'Test Plan';
        payload.RECORD_TYPE = 'דירה';
        payload.PREMIUM = '1000';
        payload.TAARICH_TCHILAT_KISUY = '2025-03-01';

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Elementary_Policy__c policy = builder.createPolicy(
            payload,
            account,
            contact,
            null,
            carrier,
            null,
            null,
            null,
            null
        );

        System.assertEquals('POL-001', policy.Policy_Number__c);
        System.assertEquals('UNIQ-001', policy.Unique_Policy_Number__c);
        System.assertEquals('Test Plan', policy.Name);
        System.assertEquals('Insurance Company', policy.Policy_Source__c);
        System.assertEquals(carrier.Id, policy.Insurance_Company__c);
        System.assertEquals(account.Id, policy.Household__c);
        System.assertEquals(contact.Id, policy.Insured_Person__c);
        System.assertEquals(
            1000,
            policy.Premium_Amount__c,
            'INSERT path must seed Premium_Amount__c from payload (recompute will overwrite later)'
        );
        System.assertEquals(
            Date.newInstance(2025, 3, 1),
            policy.Insurance_Start_Date__c,
            'INSERT path must seed Insurance_Start_Date__c from payload (recompute will overwrite later)'
        );
    }

    @isTest
    static void test_createPolicy_update_path_does_not_overwrite_premium_or_inception() {
        // On the UPDATE path (existPolicy != null with an Id), createPolicy must
        // NOT overwrite Premium_Amount__c or Insurance_Start_Date__c — those are
        // owned exclusively by the T9 Phase E recompute-from-children.
        Account account = new Account(Name = 'Account');
        insert account;
        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;

        // Seed an existing EP with known premium + inception values
        Elementary_Policy__c existing = new Elementary_Policy__c(
            Name = 'ExistingEP',
            Premium_Amount__c = 900,
            Insurance_Start_Date__c = Date.newInstance(2025, 1, 1)
        );
        insert existing;

        // Payload carries new values that the UPDATE path must NOT apply
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.PREMIUM = '5000';
        payload.TAARICH_TCHILAT_KISUY = '2026-04-01';

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Elementary_Policy__c result = b.createPolicy(
            payload,
            account,
            contact,
            existing,
            null,
            null,
            null,
            null,
            null
        );

        System.assertEquals(
            900,
            result.Premium_Amount__c,
            'createPolicy UPDATE path must NOT overwrite Premium_Amount__c (recompute is canonical)'
        );
        System.assertEquals(
            Date.newInstance(2025, 1, 1),
            result.Insurance_Start_Date__c,
            'createPolicy UPDATE path must NOT overwrite Insurance_Start_Date__c (recompute sets inception)'
        );
    }

    @isTest
    static void test_createPolicy_uses_existPolicy_when_provided() {
        Account account = new Account(Name = 'Test Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'Test Contact',
            AccountId = account.Id
        );
        insert contact;

        Elementary_Policy__c existing = new Elementary_Policy__c(
            Name = 'Existing'
        );
        insert existing;

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_O_HESHBON = 'POL-EXIST';

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Elementary_Policy__c result = builder.createPolicy(
            payload,
            account,
            contact,
            existing,
            null,
            null,
            null,
            null,
            null
        );

        System.assertEquals(
            existing.Id,
            result.Id,
            'Should return the same existing policy instance'
        );
        System.assertEquals('POL-EXIST', result.Policy_Number__c);
    }

    @isTest
    static void test_createPolicy_header_branch_fallback() {
        Account account = new Account(Name = 'Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.HEADER_BRANCH = '039999';

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Elementary_Policy__c policy = builder.createPolicy(
            payload,
            account,
            contact,
            null,
            null,
            null,
            null,
            null,
            null
        );

        System.assertNotEquals(
            null,
            policy.RecordTypeId,
            'Record type should be set from HEADER_BRANCH'
        );
    }

    @isTest
    static void test_createPolicy_sug_polisa_mapping() {
        Account account = new Account(Name = 'Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;

        ProdukziaWrapper.PolicyPayload payload1 = new ProdukziaWrapper.PolicyPayload();
        payload1.SUG_POLISA = '1';

        ProdukziaWrapper.PolicyPayload payload2 = new ProdukziaWrapper.PolicyPayload();
        payload2.SUG_POLISA = '2';

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Elementary_Policy__c p1 = builder.createPolicy(
            payload1,
            account,
            contact,
            null,
            null,
            null,
            null,
            null,
            null
        );
        Elementary_Policy__c p2 = builder.createPolicy(
            payload2,
            account,
            contact,
            null,
            null,
            null,
            null,
            null,
            null
        );

        System.assertEquals('New', p1.Policy_Type__c);
        System.assertEquals('Renewal', p2.Policy_Type__c);
    }

    @isTest
    static void test_createPolicy_date_formats() {
        Account account = new Account(Name = 'Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.TAARICH_HITZTARFUT_MUTZAR = '20230115';
        payload.TAARICH_ZMAN_PIRAON = '2024-06-30';

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Elementary_Policy__c policy = builder.createPolicy(
            payload,
            account,
            contact,
            null,
            null,
            null,
            null,
            null,
            null
        );

        System.assertEquals(
            Date.newInstance(2023, 1, 15),
            policy.Effective_Date__c
        );
        System.assertEquals(
            Date.newInstance(2024, 6, 30),
            policy.Expiration_Date__c
        );
    }

    @isTest
    static void test_createPolicy_external_id_linking() {
        Account account = new Account(Batch_External_ID__c = 'EXT-ACC-001');
        Contact contact = new Contact(Batch_External_ID__c = 'EXT-CON-001');

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Elementary_Policy__c policy = builder.createPolicy(
            payload,
            account,
            contact,
            null,
            null,
            null,
            null,
            null,
            null
        );

        System.assertEquals(
            'EXT-ACC-001',
            policy.Household__r.Batch_External_ID__c
        );
        System.assertEquals(
            'EXT-CON-001',
            policy.Insured_Person__r.Batch_External_ID__c
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // createCover
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_createCover_sets_fields() {
        Account account = new Account(Name = 'Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;

        Account carrier = new Account(Name = 'Carrier');
        insert carrier;

        Elementary_Policy__c policy = new Elementary_Policy__c(
            Name = 'Test Policy'
        );
        insert policy;

        ProdukziaWrapper.Kisui coverData = new ProdukziaWrapper.Kisui();
        coverData.SHEM_KISUI_YATZRAN = 'Life Cover';
        coverData.PREMIUM = '500';
        coverData.TAARICH_TCHILAT_KISUY = '2023-01-01';
        coverData.TAARICH_TOM_KISUY = '2024-01-01';

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Policy_Coverage__c cover = builder.createCover(
            coverData,
            policy,
            account,
            contact,
            carrier,
            null,
            '039999',
            true
        );

        System.assertEquals('Life Cover', cover.Name);
        System.assertEquals('Insurance Company', cover.Source__c);
        System.assertEquals(account.Id, cover.Household__c);
        System.assertEquals(contact.Id, cover.Contact__c);
        System.assertEquals(policy.Id, cover.Elementary_Policy__c);
        System.assertEquals(carrier.Id, cover.Carrier__c);
        System.assertEquals('039999', cover.Branch__c);
        System.assertEquals(500, cover.Actual_Insurance_Payment_Cur__c);
    }

    @isTest
    static void test_createCover_external_id_linking() {
        Account account = new Account(Batch_External_ID__c = 'EXT-A');
        Contact contact = new Contact(Batch_External_ID__c = 'EXT-C');
        Elementary_Policy__c policy = new Elementary_Policy__c(
            Unique_Policy_Number__c = 'UNIQ-123'
        );

        ProdukziaWrapper.Kisui coverData = new ProdukziaWrapper.Kisui();

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Policy_Coverage__c cover = builder.createCover(
            coverData,
            policy,
            account,
            contact,
            null,
            null,
            null,
            false
        );

        System.assertEquals('EXT-A', cover.Household__r.Batch_External_ID__c);
        System.assertEquals('EXT-C', cover.Contact__r.Batch_External_ID__c);
        System.assertEquals(
            'UNIQ-123',
            cover.Elementary_Policy__r.Unique_Policy_Number__c
        );
    }

    @isTest
    static void test_createCover_tags_branch_and_sets_single_kisui_premium() {
        Account account = new Account(Name = 'Account');
        insert account;
        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;
        Elementary_Policy__c policy = new Elementary_Policy__c(Name = 'P');
        insert policy;

        ProdukziaWrapper.Kisui k = new ProdukziaWrapper.Kisui();
        k.SHEM_KISUI_YATZRAN = 'Only Cover';
        k.PREMIUM = '777';

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Policy_Coverage__c cover = b.createCover(
            k,
            policy,
            account,
            contact,
            null,
            null,
            '039999',
            true
        );

        System.assertEquals(
            '039999',
            cover.Branch__c,
            'Branch tagged from branchCode'
        );
        System.assertEquals(
            777,
            cover.Actual_Insurance_Payment_Cur__c,
            'Single-Kisui branch: coverage premium = branch total'
        );
    }

    @isTest
    static void test_createCover_multi_kisui_branch_nulls_premium() {
        Account account = new Account(Name = 'Account');
        insert account;
        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;
        Elementary_Policy__c policy = new Elementary_Policy__c(Name = 'P');
        insert policy;

        ProdukziaWrapper.Kisui k = new ProdukziaWrapper.Kisui();
        k.SHEM_KISUI_YATZRAN = 'One of many';
        k.PREMIUM = '500';

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Policy_Coverage__c cover = b.createCover(
            k,
            policy,
            account,
            contact,
            null,
            null,
            '079999',
            false
        );

        System.assertEquals('079999', cover.Branch__c);
        System.assertEquals(
            null,
            cover.Actual_Insurance_Payment_Cur__c,
            'Multi-Kisui branch: per-coverage premium is unrecoverable -> null'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // createInput
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_createInput_sets_fields() {
        Account account = new Account(Name = 'Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'Contact',
            AccountId = account.Id
        );
        insert contact;

        Account carrier = new Account(Name = 'Carrier');
        insert carrier;

        Elementary_Policy__c policy = new Elementary_Policy__c(
            Name = 'Test Policy'
        );
        insert policy;
        policy.Policy_Number__c = 'POL-123';

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Input_From_External_System__c input = builder.createInput(
            null,
            policy,
            account,
            contact,
            carrier
        );

        System.assertEquals(account.Id, input.Household__c);
        System.assertEquals(contact.Id, input.Insured_Person__c);
        System.assertEquals(policy.Id, input.Elementary_Policy__c);
        System.assertEquals('POL-123', input.Policy_Number__c);
        System.assertEquals(carrier.Id, input.Carrier__c);
    }

    @isTest
    static void test_createInput_external_id_linking() {
        Account account = new Account(Batch_External_ID__c = 'EXT-A');
        Contact contact = new Contact(Batch_External_ID__c = 'EXT-C');
        Elementary_Policy__c policy = new Elementary_Policy__c();

        ElementaryPratBuilder builder = new ElementaryPratBuilder();
        Input_From_External_System__c input = builder.createInput(
            null,
            policy,
            account,
            contact,
            null
        );

        System.assertEquals('EXT-A', input.Household__r.Batch_External_ID__c);
        System.assertEquals(
            'EXT-C',
            input.Insured_Person__r.Batch_External_ID__c
        );
    }

    @isTest
    static void test_createPolicy_existPolicyAndAgentMissingFields_doesNotThrow() {
        // Regression: the PoliciesBatchProcessor SOQL doesn't include
        // Sell_Rep__c on the existing policy nor Agent__c on the
        // Agent_Number record, so reading those fields used to throw
        // SObjectException and abort the whole chunk. createPolicy must
        // tolerate both being absent via getPopulatedFieldsAsMap().
        Account account = new Account(Name = 'Test Account');
        insert account;

        Contact contact = new Contact(
            LastName = 'NoSellRep',
            AccountId = account.Id
        );
        insert contact;

        Elementary_Policy__c seed = new Elementary_Policy__c(
            Name = 'SeedNoSellRep'
        );
        insert seed;

        // Other fields createPolicy reads (Household__c, Insured_Person__c, …)
        // are included so the test isolates the Sell_Rep__c fix.
        Elementary_Policy__c existPolicy = [
            SELECT Id, Policy_Number__c, Household__c, Insured_Person__c
            FROM Elementary_Policy__c
            WHERE Id = :seed.Id
            LIMIT 1
        ];

        Id rtInsurance = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();
        Account carrier = new Account(
            Name = 'NSR Insurance',
            RecordTypeId = rtInsurance,
            Carrier_Email__c = 'nsr-carrier@test.com',
            Vat_Number__c = '999000222'
        );
        insert carrier;

        Id rtAgency = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        Account profitCenter = new Account(
            Name = 'NSR Agency',
            RecordTypeId = rtAgency,
            Mobile_Phone__c = '050-1112222'
        );
        insert profitCenter;

        Agent_Number__c agent = new Agent_Number__c(
            Agent_Number_in_the_Insure__c = '4242',
            Insurance_Company__c = carrier.Id,
            Profit_Center__c = profitCenter.Id
        );
        insert agent;

        Agent_Number__c agentRow = [
            SELECT
                Id,
                Agent_Number_in_the_Insure__c,
                Contact_Person_Joint_Agent_Name__c
            FROM Agent_Number__c
            WHERE Id = :agent.Id
            LIMIT 1
        ];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_O_HESHBON = 'POL-NSR';
        payload.MPR_MEFITZ_BE_YATZRAN = '4242';

        Map<String, Agent_Number__c> agentMap = new Map<String, Agent_Number__c>{
            '4242' => agentRow
        };

        ElementaryPratBuilder builder = new ElementaryPratBuilder();

        Test.startTest();
        Elementary_Policy__c result;
        try {
            result = builder.createPolicy(
                payload,
                account,
                contact,
                existPolicy,
                null,
                agentMap,
                null,
                null,
                null
            );
        } catch (System.SObjectException e) {
            System.assert(
                false,
                'createPolicy must not throw SObjectException when Sell_Rep__c / Agent__c are not in the SOQL projection: ' +
                e.getMessage()
            );
        }
        Test.stopTest();

        System.assertEquals(
            seed.Id,
            result.Id,
            'Returns the existing policy instance'
        );
        System.assertEquals(
            agentRow.Id,
            result.Agent_Number__c,
            'Agent lookup was set on the policy'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // createAddition (Task 8 — ledger builder)
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_createAddition_initial_when_tosefet_zero() {
        Elementary_Policy__c ep = new Elementary_Policy__c(Name = 'P');
        insert ep;
        ProdukziaWrapper.Endorsement e = new ProdukziaWrapper.Endorsement();
        e.GIRSAT_TOSEFET = '0';
        e.PREMIUM = '1200';
        e.TAARICH_TCHILAT_KISUY = '2026-01-01';

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Addition__c a = b.createAddition(e, ep.Id, null, '039999');

        System.assertEquals(ep.Id, a.Elementary_Policy__c);
        System.assertEquals(
            'Initial',
            a.Addition_Type__c,
            'tosefet 0 -> Initial'
        );
        System.assertEquals(
            1200,
            a.Premium_Delta__c,
            'delta stored DIRECTLY (not new-stored)'
        );
        System.assertEquals('039999', a.Branch__c);
        System.assertEquals('0', a.Tosefet_Version__c);
        System.assertEquals(Date.newInstance(2026, 1, 1), a.Start_Date__c);
    }

    @isTest
    static void test_createAddition_premium_increase_when_positive_delta() {
        Elementary_Policy__c ep = new Elementary_Policy__c(Name = 'P');
        insert ep;
        ProdukziaWrapper.Endorsement e = new ProdukziaWrapper.Endorsement();
        e.GIRSAT_TOSEFET = '3';
        e.PREMIUM = '120'; // positive period delta

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Addition__c a = b.createAddition(e, ep.Id, null, '039999');

        System.assertEquals(
            'Premium_Increase',
            a.Addition_Type__c,
            'tosefet>0 & delta>0 -> Premium_Increase'
        );
        System.assertEquals(
            120,
            a.Premium_Delta__c,
            'positive delta stored directly'
        );
    }

    @isTest
    static void test_createAddition_details_change_when_zero_delta() {
        Elementary_Policy__c ep = new Elementary_Policy__c(Name = 'P');
        insert ep;
        ProdukziaWrapper.Endorsement e = new ProdukziaWrapper.Endorsement();
        e.GIRSAT_TOSEFET = '2';
        e.PREMIUM = '0'; // zero period delta -> details-only change

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Addition__c a = b.createAddition(e, ep.Id, null, '039999');

        System.assertEquals(
            'Details_Change',
            a.Addition_Type__c,
            'tosefet>0 & delta==0 -> Details_Change'
        );
        System.assertEquals(
            0,
            a.Premium_Delta__c,
            'zero delta stored directly'
        );
    }

    @isTest
    static void test_createAddition_sets_produkzia_reason() {
        Elementary_Policy__c ep = new Elementary_Policy__c(Name = 'P');
        insert ep;
        ProdukziaWrapper.Endorsement e = new ProdukziaWrapper.Endorsement();
        e.GIRSAT_TOSEFET = '1';
        e.PREMIUM = '75';

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Addition__c a = b.createAddition(e, ep.Id, null, '039999');

        System.assertEquals(
            'Produkzia Endorsement',
            a.Reason_for_Addition__c,
            'reason stamped generically for every produkzia endorsement'
        );
    }

    @isTest
    static void test_createAddition_refund_reversal_when_negative_delta() {
        Elementary_Policy__c ep = new Elementary_Policy__c(Name = 'P');
        insert ep;
        ProdukziaWrapper.Endorsement e = new ProdukziaWrapper.Endorsement();
        e.GIRSAT_TOSEFET = '3';
        e.PREMIUM = '-51'; // negative period delta (refund/reversal) is legitimate

        ElementaryPratBuilder b = new ElementaryPratBuilder();
        Addition__c a = b.createAddition(e, ep.Id, null, '039999');

        System.assertEquals(
            'Refund_Reversal',
            a.Addition_Type__c,
            'tosefet>0 & delta<0 -> Refund_Reversal'
        );
        System.assertEquals(
            -51,
            a.Premium_Delta__c,
            'negative delta preserved (no clamp)'
        );
    }
}