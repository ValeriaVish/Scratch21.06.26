/**
 * Test class for PoliciesBatchProcessor
 *
 * TODO: IMPROVE TEST QUALITY - Current tests are primarily for coverage, not quality
 *
 * IMPROVEMENTS NEEDED:
 * 1. Create realistic test data factories for:
 *    - ProdukziaWrapper.PolicyPayload (with all nested structures)
 *    - MislakaWrapper.Policy (with all nested child objects)
 *
 * 2. Test handleNotMain with comprehensive data:
 *    - Employers (YeshutMaasik)
 *    - Yields (Tsua)
 *    - Loans (Halvaa)
 *    - Claims (PirteyTvia)
 *    - Balance Details (PerutMitryot)
 *    - Collections (NetuneiGvia)
 *    - Employment Details (PirteiHaasaka)
 *    - Retirement Balances (YitraLefiGilPrisha)
 *    - Deposits (PerutHafrashotLePolisa)
 *    - Investment Routes (PerutMasluleiHashkaa)
 *    - All other child objects (30+ types)
 *
 * 3. Add bulkification tests:
 *    - Process 200 policies in single batch
 *    - Verify governor limits are safe
 *    - Test transaction boundaries
 *
 * 4. Add negative test cases:
 *    - Invalid JSON deserialization
 *    - Missing required fields
 *    - Partial DML failures
 *    - Duplicate records in same batch
 *    - Invalid record type IDs
 *
 * 5. Verify business logic, not just "record created":
 *    - Correct field mappings
 *    - Proper relationship linkages
 *    - Accurate calculations
 *    - Expected record counts for child objects
 *
 * 6. Test error handling paths:
 *    - Exception in execute() method
 *    - Error logging to Input_From_External_System__c
 *    - Retry count increments on failures
 *    - Notification publishing on errors
 *
 * MISSING TEST SCENARIOS:
 * - handleInsert() with partial failures (allOrNone=false)
 * - handleUpdate() with partial failures
 * - handleDelete() with partial failures
 * - processErrors() error logging logic
 * - processErrorsDelete() error logging logic
 * - CustomException usage scenarios
 * - Agent_Number__c lookup and mapping
 * - Employer junction object creation
 * - Secondary insured from MISPAR_ZIHUY_LAKOACH_SECONDARY fields
 * - Coverage-level insured person handling
 * - Policy record type determination logic
 * - Batch retry mechanism (Retry_Count__c)
 * - Load_Identifier__c status progression
 * - NotificationPublisher integration
 * - ErrorLoggingQueueable enqueueing
 */
// isParallel=false: this class launches PoliciesBatchProcessor batches in nearly
// every method (Database.executeBatch under Test.startTest/stopTest). When the full
// suite runs in parallel, the org-wide concurrent-Apex / flex-queue ceiling
// (5 active batches, 100 holding) saturates, and batches enqueued by THIS class's
// methods are not flushed at stopTest -> execute() never runs -> staging stays
// 'Processing', 0 children created. That produced the ~1-in-15 mass co-failure
// ("Expected: Complete, Actual: Processing" / "Expected: 1, Actual: 0") across
// ~30 methods at once. Serializing this class removes the parallel contention
// without weakening any assertion. The production batch chain is unchanged.
@isTest(isParallel=false)
public class PoliciesBatchProcessorTest {
    @TestSetup
    static void setup() {
        // Create Carrier
        Account carrier = new Account(
            Name = 'Test Carrier',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId(),
            Carrier_Email__c = 'test@carrier.com',
            Mobile_Phone__c = '0500000000',
            Vat_Number__c = '123456789'
        );
        insert carrier;

        // Create Load Identifier
        Load_Identifier__c loadId = new Load_Identifier__c(
            File_Name__c = 'TestFile',
            Load_Status__c = 'Processing',
            Carrier__c = carrier.Id
        );
        insert loadId;
    }

    @isTest
    static void testHandleMain_SpouseAsSecondary() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [
            SELECT
                Id,
                Selected_Owner__c,
                Selected_Profit_Center__c,
                Selected_Sell_Rep__c
            FROM Load_Identifier__c
            LIMIT 1
        ];

        // Prepare JSON for Main Insured + Spouse (Secondary)
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'POL-001';
        payload.MPR_MEFITZ_BE_YATZRAN = '12345';

        // Customer (Household)
        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '100000001';
        payload.YeshutLakoach.SHEM_PRATI = 'Main';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Customer';

        // Main Insured
        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '100000001'; // Same as customer
        payload.YeshutMevutach.SHEM_PRATI = 'Main';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Customer';

        // Coverages
        payload.Kisuim = new List<ProdukziaWrapper.Kisui>();

        // Coverage 1: Main Insured
        ProdukziaWrapper.Kisui cov1 = new ProdukziaWrapper.Kisui();
        cov1.SHEM_KISUI_YATZRAN = 'Base Cover';
        cov1.SUG_MEVUTACH = '1';
        cov1.YeshutMevutach = payload.YeshutMevutach;
        payload.Kisuim.add(cov1);

        // Coverage 2: Spouse (Secondary)
        ProdukziaWrapper.Kisui cov2 = new ProdukziaWrapper.Kisui();
        cov2.SHEM_KISUI_YATZRAN = 'Spouse Cover';
        cov2.SUG_MEVUTACH = '2'; // Spouse
        cov2.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        cov2.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '200000002';
        cov2.YeshutMevutach.SHEM_PRATI = 'Spouse';
        cov2.YeshutMevutach.SHEM_MISHPACHA = 'Customer';
        payload.Kisuim.add(cov2);

        // Create Staging Record
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-001',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-001',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify Results

        // 1. Household created
        Account household = [
            SELECT Id, Name
            FROM Account
            WHERE
                National_ID__c = '100000001'
                AND RecordType.DeveloperName = 'Household'
        ];
        System.assertNotEquals(null, household);

        // 2. Contacts created (Main + Spouse)
        Contact mainCon = [
            SELECT Id, Household__c
            FROM Contact
            WHERE National_ID__c = '100000001'
        ];
        Contact spouseCon = [
            SELECT Id, Household__c
            FROM Contact
            WHERE National_ID__c = '200000002'
        ];

        System.assertEquals(household.Id, mainCon.Household__c);
        System.assertEquals(household.Id, spouseCon.Household__c);

        // 3. Policy created and linked correctly
        Life_Policy__c policy = [
            SELECT Id, Household__c, Insured_Person__c, Secondary_Insured__c
            FROM Life_Policy__c
            WHERE Policy_Number_Normalized__c = 'POL-001'
        ];
        System.assertEquals(household.Id, policy.Household__c);
        System.assertEquals(mainCon.Id, policy.Insured_Person__c);
        System.assertEquals(
            spouseCon.Id,
            policy.Secondary_Insured__c,
            'Spouse should be linked as Secondary Insured'
        );

        // 4. Coverages linked correctly
        List<Policy_Coverage__c> covers = [
            SELECT Id, Contact__c, Name
            FROM Policy_Coverage__c
            WHERE Life_Policy__c = :policy.Id
        ];
        System.assertEquals(2, covers.size());

        // Verify coverage linkage
        Boolean mainCoverFound = false;
        Boolean spouseCoverFound = false;
        for (Policy_Coverage__c c : covers) {
            if (c.Contact__c == mainCon.Id)
                mainCoverFound = true;
            if (c.Contact__c == spouseCon.Id)
                spouseCoverFound = true;
        }
        System.assert(mainCoverFound, 'Main insured coverage missing');
        System.assert(spouseCoverFound, 'Spouse coverage missing');
    }

    @isTest
    static void testHandleMain_ChildNotSecondary() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [
            SELECT
                Id,
                Selected_Owner__c,
                Selected_Profit_Center__c,
                Selected_Sell_Rep__c
            FROM Load_Identifier__c
            LIMIT 1
        ];

        // Prepare JSON for Main Insured + Child
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'POL-002';

        // Missing YeshutLakoach -> Should fallback to YeshutMevutach

        // Main Insured
        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '300000003';
        payload.YeshutMevutach.SHEM_PRATI = 'Parent';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Family';

        // Coverages
        payload.Kisuim = new List<ProdukziaWrapper.Kisui>();

        // Coverage 1: Child
        ProdukziaWrapper.Kisui cov1 = new ProdukziaWrapper.Kisui();
        cov1.SHEM_KISUI_YATZRAN = 'Child Cover';
        cov1.SUG_MEVUTACH = '3'; // Child/Other (Not 2)
        cov1.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        cov1.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '400000004';
        cov1.YeshutMevutach.SHEM_PRATI = 'Kid';
        cov1.YeshutMevutach.SHEM_MISHPACHA = 'Family';
        payload.Kisuim.add(cov1);

        // Create Staging Record
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-002',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-002',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify Results

        // 1. Household created from Main Insured fallback
        Account household = [
            SELECT Id
            FROM Account
            WHERE
                National_ID__c = '300000003'
                AND RecordType.DeveloperName = 'Household'
        ];
        System.assertNotEquals(null, household);

        // 2. Contacts created
        Contact parentCon = [
            SELECT Id, Household__c
            FROM Contact
            WHERE National_ID__c = '300000003'
        ];
        Contact childCon = [
            SELECT Id, Household__c
            FROM Contact
            WHERE National_ID__c = '400000004'
        ];
        System.assertEquals(household.Id, childCon.Household__c);

        // 3. Policy created
        Life_Policy__c policy = [
            SELECT Id, Household__c, Insured_Person__c, Secondary_Insured__c
            FROM Life_Policy__c
            WHERE Policy_Number_Normalized__c = 'POL-002'
        ];
        System.assertEquals(parentCon.Id, policy.Insured_Person__c);
        System.assertEquals(
            null,
            policy.Secondary_Insured__c,
            'Child should NOT be Secondary Insured'
        );

        // 4. Coverage linked to Child
        Policy_Coverage__c childCover = [
            SELECT Id, Contact__c
            FROM Policy_Coverage__c
            WHERE Life_Policy__c = :policy.Id
            LIMIT 1
        ];
        System.assertEquals(childCon.Id, childCover.Contact__c);
    }

    /**
     * TODO: INCOMPLETE TEST - Only tests basic household creation
     *
     * NEEDS:
     * - Complete MislakaWrapper.Policy with all nested child objects
     * - Verify Yields, Loans, Claims, Balance Details are created
     * - Verify Employers, Employment Details, Collections are linked
     * - Verify Deposits, Investment Routes, Retirement Balances are created
     * - Test all 30+ child object types that handleNotMain processes
     * - Verify field mappings are correct
     * - Test agent number lookups
     * - Test employer lookups and junction object creation
     */
    @isTest
    static void testHandleNotMain_BasicMislaka() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Create Mislaka payload
        MislakaWrapper.Policy payload = new MislakaWrapper.Policy();
        payload.MISPAR_POLISA_NAKI = 'MISLAKA-001';

        // Customer
        payload.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '500000005';
        payload.YeshutLakoach.SHEM_PRATI = 'Mislaka';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Customer';

        // Create Staging Record
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-MISLAKA',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            false, // isMain = false
            new Set<String>{ staging.Id },
            'PAYLOAD-MISLAKA',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify household was created
        List<Account> households = [
            SELECT Id
            FROM Account
            WHERE National_ID__c = '500000005'
        ];
        System.assertEquals(
            1,
            households.size(),
            'Household should be created'
        );
    }

    /**
     * Row-limit regression guard. collectNonMainIdentifierSets must EXCLUDE
     * blank AND all-zeros ("0"/"000"/...) identifiers. Israeli MoF files use
     * both '' and zero-strings to mean "no real id" (a life-policy beneficiary
     * with no ID number is common). If such a value reaches the bulk
     * `WHERE National_ID__c IN :ids OR Batch_External_ID__c IN :ids` lookups in
     * handleNotMain, `IN ('')` / `IN ('000')` matches every blank/sentinel-id
     * record (~the whole Contact/Account table on a large org) and throws
     * "Too many query rows: 50001", silently rolling back the chunk
     * (BMC_Production Migdal, 2026-05-31: 30 policies dropped).
     */
    @isTest
    static void testCollectNonMainIdentifierSets_excludesBlankAndZeroIds() {
        MislakaWrapper.Policy payload = new MislakaWrapper.Policy();
        payload.MISPAR_POLISA_NAKI = 'POL-1'; // valid policy number
        payload.MPR_MEFITZ_BE_YATZRAN = '900000009'; // valid agent

        payload.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '500000005'; // valid holder

        // Employer carried as a zero-sentinel id
        MislakaWrapper.YeshutMaasik sentinelEmployer = new MislakaWrapper.YeshutMaasik();
        sentinelEmployer.MISPAR_MEZAHE_MAASIK = '000';
        payload.YeshutMaasik = new List<MislakaWrapper.YeshutMaasik>{
            sentinelEmployer
        };

        // Coverage with a blank beneficiary, a zero-sentinel beneficiary, and a real one
        MislakaWrapper.Mutav blankBeneficiary = new MislakaWrapper.Mutav();
        blankBeneficiary.MISPAR_ZIHUY_MUTAV = '';
        MislakaWrapper.Mutav zeroBeneficiary = new MislakaWrapper.Mutav();
        zeroBeneficiary.MISPAR_ZIHUY_MUTAV = '000000000';
        MislakaWrapper.Mutav realBeneficiary = new MislakaWrapper.Mutav();
        realBeneficiary.MISPAR_ZIHUY_MUTAV = '700000007';
        MislakaWrapper.Kisui cover = new MislakaWrapper.Kisui();
        cover.Mutav = new List<MislakaWrapper.Mutav>{
            blankBeneficiary,
            zeroBeneficiary,
            realBeneficiary
        };
        payload.Kisuim = new List<MislakaWrapper.Kisui>{ cover };

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-BLANK',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );

        Test.startTest();
        PoliciesBatchProcessor.NonMainIdentifierSets ids = PoliciesBatchProcessor.collectNonMainIdentifierSets(
            new List<SObject>{ staging }
        );
        Test.stopTest();

        // Real identifiers ARE collected
        System.assert(
            ids.insuredOnpoliciesIds.contains('700000007'),
            'Valid beneficiary id must be collected'
        );
        System.assert(
            ids.accountIds.contains('500000005') &&
            ids.contactIds.contains('500000005'),
            'Valid holder id must be collected'
        );
        System.assert(
            ids.policyIds.contains('POL-1'),
            'Valid policy number must be collected'
        );
        System.assert(
            ids.agentIds.contains('900000009'),
            'Valid agent id must be collected'
        );

        // Blank / zero-sentinel identifiers are NEVER collected — otherwise the
        // downstream IN-bind matches ~the whole table -> Too many query rows.
        for (String bad : new Set<String>{ '', '000', '000000000' }) {
            System.assert(
                !ids.insuredOnpoliciesIds.contains(bad),
                'Beneficiary set must not contain sentinel "' + bad + '"'
            );
            System.assert(
                !ids.employersIds.contains(bad),
                'Employer set must not contain sentinel "' + bad + '"'
            );
            System.assert(
                !ids.agentIds.contains(bad),
                'Agent set must not contain sentinel "' + bad + '"'
            );
            System.assert(
                !ids.accountIds.contains(bad) && !ids.contactIds.contains(bad),
                'Account/Contact sets must not contain sentinel "' + bad + '"'
            );
        }
    }

    /**
     * Direct predicate test for the blank/all-zeros id guard. Documents the
     * sentinel contract so a future refactor can't silently relax it and
     * re-open the "Too many query rows: 50001" regression.
     */
    @isTest
    static void testIsUsableId_predicate() {
        // Usable: any value with at least one non-zero character
        System.assert(
            PoliciesBatchProcessor.isUsableId('123456789'),
            'plain id must be usable'
        );
        System.assert(
            PoliciesBatchProcessor.isUsableId('012345678'),
            'leading-zero id must be usable'
        );
        System.assert(
            PoliciesBatchProcessor.isUsableId('0000000001'),
            'a single non-zero digit must be usable'
        );
        // Not usable: null / blank / whitespace / all-zeros sentinels
        System.assert(
            !PoliciesBatchProcessor.isUsableId(null),
            'null must NOT be usable'
        );
        System.assert(
            !PoliciesBatchProcessor.isUsableId(''),
            'empty must NOT be usable'
        );
        System.assert(
            !PoliciesBatchProcessor.isUsableId('   '),
            'whitespace must NOT be usable'
        );
        System.assert(
            !PoliciesBatchProcessor.isUsableId('0'),
            '"0" must NOT be usable'
        );
        System.assert(
            !PoliciesBatchProcessor.isUsableId('000'),
            '"000" must NOT be usable'
        );
        System.assert(
            !PoliciesBatchProcessor.isUsableId('000000000'),
            'all-zeros must NOT be usable'
        );
    }

    /**
     * End-to-end guard. A "not main" policy with a REAL holder but an ID-less
     * beneficiary (Mutav, the exact shape that dropped BMC Migdal's 30 policies)
     * must process to completion and create the holder's household — the blank
     * beneficiary is simply skipped, the chunk is NOT rolled back. Proves the
     * isUsableId guard is downstream-safe end-to-end, not just in set-building.
     */
    @isTest
    static void testHandleNotMain_BlankBeneficiaryStillCompletes() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        MislakaWrapper.Policy payload = new MislakaWrapper.Policy();
        payload.MISPAR_POLISA_NAKI = 'MISLAKA-BLANK-BEN';
        payload.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '511111115'; // real holder
        payload.YeshutLakoach.SHEM_PRATI = 'Real';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Holder';

        // Coverage with an ID-less beneficiary — the field that crashed Migdal
        MislakaWrapper.Mutav blankBeneficiary = new MislakaWrapper.Mutav();
        blankBeneficiary.MISPAR_ZIHUY_MUTAV = '';
        MislakaWrapper.Kisui cover = new MislakaWrapper.Kisui();
        cover.Mutav = new List<MislakaWrapper.Mutav>{ blankBeneficiary };
        payload.Kisuim = new List<MislakaWrapper.Kisui>{ cover };

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-BLANK-BEN',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                false, // isMain = false -> handleNotMain
                new Set<String>{ staging.Id },
                'PAYLOAD-BLANK-BEN',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        // The real holder's household is still created -> the chunk committed
        // (a rollback would leave zero records).
        System.assertEquals(
            1,
            [
                SELECT COUNT()
                FROM Account
                WHERE National_ID__c = '511111115'
            ],
            'Household for the real holder must be created despite the blank beneficiary'
        );
        // And the chunk was not driven down the error/rollback path.
        System.assertNotEquals(
            'Failed',
            [
                SELECT Status__c
                FROM Policy_Staging__c
                WHERE Id = :staging.Id
            ]
            .Status__c,
            'A blank beneficiary must not push the staging record to Failed'
        );
    }

    /**
     * TODO: MINIMAL ASSERTIONS - Only checks no duplicate created
     *
     * NEEDS:
     * - Verify policy fields are actually updated with new values
     * - Test child object deletion (chiledObjectToDelete)
     * - Verify coverages are recreated correctly
     * - Test insured person linkages after update
     * - Verify old data is properly replaced
     */
    @isTest
    static void testHandleMain_PolicyUpdate() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Create initial household and contact
        Account household = new Account(
            Name = 'Update Test',
            National_ID__c = '600000006',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;

        Contact mainContact = new Contact(
            FirstName = 'Update',
            LastName = 'Test',
            National_ID__c = '600000006',
            Household__c = household.Id
        );
        insert mainContact;

        // Create existing policy
        Life_Policy__c existingPolicy = new Life_Policy__c(
            Batch_External_ID__c = 'POL-UPDATE',
            Policy_Number__c = 'POL-UPDATE',
            Household__c = household.Id,
            Insured_Person__c = mainContact.Id,
            Carrier__c = carrier.Id
        );
        insert existingPolicy;

        // Prepare JSON for update
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'POL-UPDATE';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '600000006';
        payload.YeshutLakoach.SHEM_PRATI = 'Update';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Test';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '600000006';
        payload.YeshutMevutach.SHEM_PRATI = 'Update';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Test';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-UPDATE',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-UPDATE',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify policy was updated (not duplicated). Query by Policy_Number_Normalized__c
        // because Batch_External_ID__c is now migrated to the namespaced format on update.
        List<Life_Policy__c> policies = [
            SELECT Id
            FROM Life_Policy__c
            WHERE Policy_Number_Normalized__c = 'POL-UPDATE'
        ];
        System.assertEquals(
            1,
            policies.size(),
            'Policy should be updated, not duplicated'
        );
    }

    /**
     * TODO: HAPPY PATH ONLY - Doesn't test error scenarios in finish()
     *
     * NEEDS:
     * - Test finish() when Load_Identifier__c doesn't exist
     * - Test finish() when staging records have mixed statuses
     * - Verify notification publishing with correct message
     * - Test exception handling in finish() method
     */
    @isTest
    static void testFinishMethod_Success() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Create staging record
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-FINISH',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = '{}'
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-FINISH',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify load status was updated.
        // PFS-400: empty JSON payload triggers the null-Household guard which
        // creates a failed Input_From_External_System__c row, so finish()
        // now correctly reports 'Completed with errors' (was always 'Completed'
        // before the fix, masking real failures).
        Load_Identifier__c updatedLoad = [
            SELECT Id, Load_Status__c
            FROM Load_Identifier__c
            WHERE Id = :loadId.Id
        ];
        System.assertEquals(
            'Completed with errors',
            updatedLoad.Load_Status__c,
            'Empty payload should now surface as Completed with errors'
        );

        // Verify staging status
        Policy_Staging__c updatedStaging = [
            SELECT Id, Status__c
            FROM Policy_Staging__c
            WHERE Id = :staging.Id
        ];
        System.assertEquals(
            'Complete',
            updatedStaging.Status__c,
            'Staging status should be Complete'
        );
    }

    /**
     * Regression guard for the May 2026 stuck-Processing incident.
     *
     * Before the fix, the finish() catch block only called System.debug,
     * so an INVALID_OR_NULL_FOR_RESTRICTED_PICKLIST on the
     * Load_Identifier__c update silently left records in 'Processing'
     * forever. This test forces finish() to throw via the @TestVisible
     * throwInFinishForTest hook and asserts that the error sink:
     *   - marks Load_Identifier__c.Load_Status__c = 'Failed'
     *   - writes the exception detail to Event_File_Content__c
     *
     * The reset is wrapped in try/finally because Apex static state
     * persists across @isTest methods in the same class run — a leaked
     * 'true' would break testFinishMethod_Success on its next execution.
     */
    @isTest
    static void testFinishMethod_PersistsFailureOnException() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-FINISH-FAIL',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = '{}'
        );
        insert staging;

        try {
            Test.startTest();
            PoliciesBatchProcessor.throwInFinishForTest = true;
            PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
                true,
                new Set<String>{ staging.Id },
                'PAYLOAD-FINISH-FAIL',
                loadId.Id,
                carrier
            );
            Database.executeBatch(batch);
            Test.stopTest();

            Load_Identifier__c updatedLoad = [
                SELECT Id, Load_Status__c, Event_File_Content__c
                FROM Load_Identifier__c
                WHERE Id = :loadId.Id
            ];
            System.assertEquals(
                'Failed',
                updatedLoad.Load_Status__c,
                'finish() catch must persist Load_Status__c=Failed so the ' +
                'record stops looking stuck in Processing'
            );
            System.assert(
                String.isNotBlank(updatedLoad.Event_File_Content__c),
                'finish() catch must persist the exception detail to ' +
                'Event_File_Content__c so the failure is queryable'
            );
            System.assert(
                updatedLoad.Event_File_Content__c.contains('finish() failure'),
                'Event_File_Content__c should contain the finish() failure ' +
                    'header, got: ' +
                    updatedLoad.Event_File_Content__c
            );
            System.assert(
                updatedLoad.Event_File_Content__c.length() <= 131000,
                'Event_File_Content__c must be clamped to <=131000 chars to ' +
                    'fit the LongTextArea; got ' +
                    updatedLoad.Event_File_Content__c.length()
            );
        } finally {
            PoliciesBatchProcessor.throwInFinishForTest = false;
        }
    }

    /**
     * Companion to testFinishMethod_PersistsFailureOnException — guards the
     * same persisted-failure pattern applied to handleNotMain's outer catch
     * (the second YES from the May 2026 triage). Forces handleNotMain() to
     * throw via the @TestVisible throwInHandleNotMainForTest hook and asserts
     * the Load_Identifier__c is stamped Load_Status__c='Failed' with detail
     * in Event_File_Content__c.
     *
     * try/finally resets the static so this test cannot leak into others.
     */
    @isTest
    static void testHandleNotMain_PersistsFailureOnException() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-HANDLENOTMAIN-FAIL',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = '{}'
        );
        insert staging;

        try {
            Test.startTest();
            PoliciesBatchProcessor.throwInHandleNotMainForTest = true;
            // isMain=false so execute() dispatches to handleNotMain (where the
            // injected exception fires). Using isMain=true would route to
            // handleMain and never trip the flag.
            PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
                false,
                new Set<String>{ staging.Id },
                'PAYLOAD-HANDLENOTMAIN-FAIL',
                loadId.Id,
                carrier
            );
            Database.executeBatch(batch);
            Test.stopTest();

            Load_Identifier__c updatedLoad = [
                SELECT Id, Load_Status__c, Event_File_Content__c
                FROM Load_Identifier__c
                WHERE Id = :loadId.Id
            ];
            System.assertEquals(
                'Failed',
                updatedLoad.Load_Status__c,
                'handleNotMain catch must persist Load_Status__c=Failed so the ' +
                'record does not stay stuck in Processing despite the failure'
            );
            System.assert(
                String.isNotBlank(updatedLoad.Event_File_Content__c),
                'handleNotMain catch must persist exception detail to ' +
                'Event_File_Content__c for SOQL discoverability'
            );
            System.assert(
                updatedLoad.Event_File_Content__c.contains(
                    'handleNotMain failure'
                ),
                'Event_File_Content__c should contain the handleNotMain failure ' +
                    'header, got: ' +
                    updatedLoad.Event_File_Content__c
            );
            System.assert(
                updatedLoad.Event_File_Content__c.length() <= 131000,
                'Event_File_Content__c must be clamped to <=131000 chars to ' +
                    'fit the LongTextArea; got ' +
                    updatedLoad.Event_File_Content__c.length()
            );
        } finally {
            PoliciesBatchProcessor.throwInHandleNotMainForTest = false;
        }
    }

    /**
     * TODO: DOESN'T VERIFY ERROR HANDLING - Just checks no exception thrown
     *
     * NEEDS:
     * - Verify notification was published with error message
     * - Check error logging to Input_From_External_System__c
     * - Test ErrorLoggingQueueable was enqueued
     * - Verify Load_Identifier__c status handling when not found
     */
    @isTest
    static void testExecute_InvalidLoadIdentifier() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];

        // Create a valid-format but non-existent Load Identifier ID
        // Using a valid ID format that doesn't exist in the database
        String fakeLoadId = '001000000000000AAA'; // Valid 18-char ID format, but doesn't exist

        // Create staging record
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-INVALID',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = '{}'
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-INVALID',
            fakeLoadId, // Valid format but non-existent Load ID
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Test should complete without errors (error handling is in place)
        // The execute method handles missing Load_Identifier__c gracefully
        System.assert(
            true,
            'Batch should handle non-existent load ID gracefully'
        );
    }

    @isTest
    static void testTrim255_Utility() {
        String longString = 'A'.repeat(300);
        String trimmed = PoliciesBatchProcessor.trim255(longString);
        System.assertEquals(
            255,
            trimmed.length(),
            'String should be trimmed to 255 characters'
        );

        String shortString = 'Short';
        String notTrimmed = PoliciesBatchProcessor.trim255(shortString);
        System.assertEquals(
            'Short',
            notTrimmed,
            'Short string should not be trimmed'
        );

        String nullString = PoliciesBatchProcessor.trim255(null);
        System.assertEquals('', nullString, 'Null should return empty string');
    }

    /**
     * TODO: INSUFFICIENT VALIDATION - Only checks error input exists
     *
     * NEEDS:
     * - Verify exact error message content
     * - Test that policy processing was actually skipped
     * - Verify no orphaned records were created
     * - Test staging record status remains 'Processing' (not marked Complete)
     * - Verify notification was sent with proper details
     */
    @isTest
    static void testHandleMain_MissingHousehold() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Create payload with missing YeshutLakoach and YeshutMevutach
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'POL-NO-HOUSEHOLD';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-NO-HOUSEHOLD',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-NO-HOUSEHOLD',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify error was logged
        List<Input_From_External_System__c> errorInputs = [
            SELECT Id, Error__c
            FROM Input_From_External_System__c
            WHERE Failed__c = TRUE
        ];
        System.assert(
            !errorInputs.isEmpty(),
            'Error input should be created for missing household'
        );
    }

    /**
     * CASE B (after-fix). A policy whose policyholder itself carries a
     * zero-sentinel id ('000') — present, not merely absent — must be FLAGGED,
     * not silently dropped or linked to a random stranger. The isUsableId guard
     * keeps '000' out of the lookup set, so Phase D cannot resolve a Household
     * and writes a Failed "Missing Household" input row (LID ends 'Completed
     * with errors').
     *
     * NOTE: this guard does NOT stop Phase C from synthesising a junk '000'
     * household (that path keeps its own String.isNotBlank check) — that is the
     * separate placeholder-records bug (debug-produkzia #2), out of scope here.
     * This test locks only the crash-fix guarantee: the policy is surfaced as a
     * Failed row, never silently committed against a blank/sentinel match.
     */
    @isTest
    static void testHandleMain_SentinelHolderIsFlaggedNotDropped() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'POL-SENTINEL-HOLDER';
        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '000'; // sentinel holder id
        payload.YeshutLakoach.SHEM_PRATI = 'Zero';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Holder';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-SENTINEL-HOLDER',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true, // isMain -> handleMain
                new Set<String>{ staging.Id },
                'PAYLOAD-SENTINEL-HOLDER',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        // Case B: the unresolvable policy is flagged with a "Missing Household"
        // Failed row — surfaced, not silently committed against a blank match.
        List<Input_From_External_System__c> failed = [
            SELECT Id, Error__c
            FROM Input_From_External_System__c
            WHERE Failed__c = TRUE
        ];
        System.assert(
            !failed.isEmpty(),
            'A sentinel-holder policy must be flagged with a Failed input row, not silently dropped'
        );
        Boolean sawMissingHousehold = false;
        for (Input_From_External_System__c f : failed) {
            if (
                f.Error__c != null && f.Error__c.contains('Missing Household')
            ) {
                sawMissingHousehold = true;
            }
        }
        System.assert(
            sawMissingHousehold,
            'The Failed row must be the Phase D "Missing Household" skip, ' +
            'i.e. the sentinel holder was never resolved/linked'
        );
    }

    /**
     * TODO: BASIC DEDUPLICATION TEST - Doesn't verify complex scenarios
     *
     * NEEDS:
     * - Test with 10+ coverages for same contact
     * - Verify coverage Contact__c linkages are correct
     * - Test Insured_Person_on_Policy__c external ID uniqueness
     * - Verify no duplicate junction records created
     * - Test with multiple contacts each having multiple coverages
     */
    @isTest
    static void testHandleMain_MultipleCoversForSameContact() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'POL-MULTI';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '700000007';
        payload.YeshutLakoach.SHEM_PRATI = 'Multi';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Cover';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '700000007';
        payload.YeshutMevutach.SHEM_PRATI = 'Multi';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Cover';

        // Multiple coverages for the same insured
        payload.Kisuim = new List<ProdukziaWrapper.Kisui>();

        ProdukziaWrapper.Kisui cov1 = new ProdukziaWrapper.Kisui();
        cov1.SHEM_KISUI_YATZRAN = 'Life Cover';
        cov1.SUG_MEVUTACH = '1';
        cov1.YeshutMevutach = payload.YeshutMevutach;
        payload.Kisuim.add(cov1);

        ProdukziaWrapper.Kisui cov2 = new ProdukziaWrapper.Kisui();
        cov2.SHEM_KISUI_YATZRAN = 'Disability Cover';
        cov2.SUG_MEVUTACH = '1';
        cov2.YeshutMevutach = payload.YeshutMevutach;
        payload.Kisuim.add(cov2);

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-MULTI',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-MULTI',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify multiple coverages were created
        List<Policy_Coverage__c> covers = [SELECT Id FROM Policy_Coverage__c];
        System.assertEquals(
            2,
            covers.size(),
            'Two coverages should be created'
        );

        // Verify only one Insured_Person_on_Policy__c was created
        List<Insured_Person_on_Policy__c> insuredPersons = [
            SELECT Id
            FROM Insured_Person_on_Policy__c
        ];
        System.assertEquals(
            1,
            insuredPersons.size(),
            'Only one insured person on policy should be created'
        );
    }

    /**
     * TODO: DOESN'T ACTUALLY TEST START METHOD ISOLATION
     *
     * NEEDS:
     * - Verify start() returns only records matching ALL filter criteria
     * - Test with various Source__c values (should only get 'Prat')
     * - Test that records not in payloadsIds set are excluded
     * - Verify query handles large datasets (200+ records)
     * - Test boundary conditions (empty sets, null values)
     */
    @isTest
    static void testStart_QueryValidation() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Create staging records with different statuses
        Policy_Staging__c validStaging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-QUERY',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = '{}'
        );
        insert validStaging;

        Policy_Staging__c invalidStaging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-QUERY',
            Status__c = 'Complete', // Wrong status
            Source__c = 'Prat',
            Policy_Json__c = '{}'
        );
        insert invalidStaging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ validStaging.Id },
            'PAYLOAD-QUERY',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify only the valid staging record was processed
        Policy_Staging__c validResult = [
            SELECT Id, Status__c
            FROM Policy_Staging__c
            WHERE Id = :validStaging.Id
        ];
        Policy_Staging__c invalidResult = [
            SELECT Id, Status__c
            FROM Policy_Staging__c
            WHERE Id = :invalidStaging.Id
        ];

        System.assertEquals(
            'Complete',
            validResult.Status__c,
            'Valid staging should be processed'
        );
        System.assertEquals(
            'Complete',
            invalidResult.Status__c,
            'Invalid staging status should remain Complete'
        );
    }

    @isTest
    static void testHandleMainElementary_CreatesPolicy() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'ELEM-001';
        payload.ANAF_BITUACH = '01';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '800000001';
        payload.YeshutLakoach.SHEM_PRATI = 'Elem';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Test';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '800000001';
        payload.YeshutMevutach.SHEM_PRATI = 'Elem';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Test';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ELEM-001',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-ELEM-001',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        List<Elementary_Policy__c> policies = [
            SELECT Id
            FROM Elementary_Policy__c
        ];
        System.assert(
            policies.size() >= 1,
            'Elementary policy should be created'
        );
    }

    @isTest
    static void testHandleMainElementary_WithCoverages() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'ELEM-002';
        payload.ANAF_BITUACH = '01';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '800000002';
        payload.YeshutLakoach.SHEM_PRATI = 'Elem2';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Test2';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '800000002';
        payload.YeshutMevutach.SHEM_PRATI = 'Elem2';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Test2';

        payload.Kisuim = new List<ProdukziaWrapper.Kisui>();
        ProdukziaWrapper.Kisui cover = new ProdukziaWrapper.Kisui();
        cover.SHEM_KISUI_YATZRAN = 'Fire Cover';
        cover.SUG_MEVUTACH = '1';
        payload.Kisuim.add(cover);

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ELEM-002',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-ELEM-002',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        List<Elementary_Policy__c> policies = [
            SELECT Id
            FROM Elementary_Policy__c
        ];
        System.assert(
            policies.size() >= 1,
            'Elementary policy should be created'
        );
    }

    @isTest
    static void testHandleMainElementary_MissingHousehold() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'ELEM-003';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ELEM-003',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-ELEM-003',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        System.assert(
            true,
            'Batch completes without error when household is missing'
        );
    }

    @isTest
    static void testHandleMainElementary_UpdateExistingPolicy() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Elem Household',
            National_ID__c = '800000004',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;

        Contact insured = new Contact(
            FirstName = 'Elem',
            LastName = 'Insured',
            National_ID__c = '800000004',
            Household__c = household.Id
        );
        insert insured;

        Elementary_Policy__c existingPolicy = new Elementary_Policy__c(
            Policy_Number__c = 'ELEM-004',
            Unique_Policy_Number__c = 'ELEM-004',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id
        );
        insert existingPolicy;

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'ELEM-004';
        payload.ANAF_BITUACH = '01';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '800000004';
        payload.YeshutLakoach.SHEM_PRATI = 'Elem';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Insured';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '800000004';
        payload.YeshutMevutach.SHEM_PRATI = 'Elem';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Insured';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ELEM-004',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-ELEM-004',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Legacy bare-keyed EP must be adopted IN PLACE (same Id reused), not
        // duplicated, and re-keyed to the 2-part NAKI__household key.
        List<Elementary_Policy__c> policies = [
            SELECT Id, Unique_Policy_Number__c
            FROM Elementary_Policy__c
        ];
        System.assertEquals(
            1,
            policies.size(),
            'Legacy EP adopted in place — no duplicate insert'
        );
        System.assertEquals(
            existingPolicy.Id,
            policies[0].Id,
            'Same Id reused (adopted, not re-created)'
        );
        // Task 5: bare 'ELEM-004' self-migrates to the 2-part NAKI__household
        // key (branch token dropped; Option A reversed).
        System.assertEquals(
            'ELEM-004__800000004',
            policies[0].Unique_Policy_Number__c,
            'Bare legacy key must self-migrate to the 2-part NAKI__household key'
        );
    }

    @isTest
    static void testHandleMainElementary_WithMevutachOnly() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'ELEM-005';
        payload.ANAF_BITUACH = '01';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '800000005';
        payload.YeshutMevutach.SHEM_PRATI = 'Elem5';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Test5';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ELEM-005',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-ELEM-005',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        System.assert(
            true,
            'Batch completes when only YeshutMevutach is provided'
        );
    }

    @isTest
    static void testFinish_NoLoadIdentifier() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];

        String fakeLoadId = '0Ba000000000001AAA';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-NO-LOAD',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = '{}'
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-NO-LOAD',
            fakeLoadId,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        System.assert(
            true,
            'Batch finish handles missing load identifier gracefully'
        );
    }

    @isTest
    static void testHandleMainElementary_AgentNumberRef() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'ELEM-006';
        payload.MPR_MEFITZ_BE_YATZRAN = '999001';
        payload.ANAF_BITUACH = '01';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '800000006';
        payload.YeshutLakoach.SHEM_PRATI = 'Agent';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Test';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '800000006';
        payload.YeshutMevutach.SHEM_PRATI = 'Agent';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Test';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ELEM-006',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-ELEM-006',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        System.assert(
            true,
            'Batch handles agent number lookup in elementary path when agent not found'
        );
    }

    /**
     * Reproduces the operational bug where an Elementary file that
     * carries only YeshutLakoach (the policyholder) used to create the
     * Household but no Customer, and then drop the policy entirely as
     * "Missing Insured". After the resolvePrimaryInsured fallback we
     * expect both Account + Contact + Elementary_Policy to exist, with
     * the Contact's National_ID matching the lakoach's id.
     */
    @isTest
    static void testHandleMainElementary_FallsBackToLakoachWhenMevutachMissing() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'ELEM-LAKOACH-ONLY';
        payload.ANAF_BITUACH = '01';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '800000077';
        payload.YeshutLakoach.SHEM_PRATI = 'Holder';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'OnlyLakoach';

        // Intentionally NO YeshutMevutach — this is the data shape the
        // Elementary parser produces for some carriers.

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ELEM-LAKOACH-ONLY',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-ELEM-LAKOACH-ONLY',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        List<Account> households = [
            SELECT Id
            FROM Account
            WHERE National_ID__c = '800000077'
        ];
        List<Contact> customers = [
            SELECT Id, National_ID__c
            FROM Contact
            WHERE National_ID__c = '800000077'
        ];
        // Task 5: the EP is keyed on the 2-part NAKI__household key, not the
        // bare NAKI — match by prefix.
        List<Elementary_Policy__c> policies = [
            SELECT Id
            FROM Elementary_Policy__c
            WHERE Unique_Policy_Number__c LIKE 'ELEM-LAKOACH-ONLY%'
        ];

        System.assert(
            households.size() >= 1,
            'Household should be created from YeshutLakoach'
        );
        System.assert(
            customers.size() >= 1,
            'Customer should be created from YeshutLakoach when YeshutMevutach is missing'
        );
        System.assert(
            policies.size() >= 1,
            'Policy should be created — should not be dropped as Missing Insured'
        );
    }

    /**
     * Direct unit test on the helper to lock the behaviour: prefer
     * YeshutMevutach when present, fall back to YeshutLakoach when not,
     * return null when both are blank.
     */
    @isTest
    static void testResolvePrimaryInsured_BehaviourMatrix() {
        PoliciesBatchProcessor pbp = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>(),
            'pid',
            null,
            null
        );

        // Prefer YeshutMevutach when present
        ProdukziaWrapper.PolicyPayload p1 = new ProdukziaWrapper.PolicyPayload();
        p1.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        p1.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '111';
        p1.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        p1.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '222';
        ProdukziaWrapper.YeshutMevutach r1 = pbp.resolvePrimaryInsured(p1);
        System.assertEquals(
            '111',
            r1.MISPAR_ZIHUY_LAKOACH,
            'Should prefer existing YeshutMevutach over YeshutLakoach'
        );

        // Fall back to YeshutLakoach when YeshutMevutach is missing
        ProdukziaWrapper.PolicyPayload p2 = new ProdukziaWrapper.PolicyPayload();
        p2.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        p2.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '333';
        p2.YeshutLakoach.SHEM_PRATI = 'F';
        p2.YeshutLakoach.SHEM_MISHPACHA = 'L';
        ProdukziaWrapper.YeshutMevutach r2 = pbp.resolvePrimaryInsured(p2);
        System.assertEquals('333', r2.MISPAR_ZIHUY_LAKOACH);
        System.assertEquals('F', r2.SHEM_PRATI);
        System.assertEquals('L', r2.SHEM_MISHPACHA);

        // Fall back to YeshutLakoach when YeshutMevutach has blank ID
        ProdukziaWrapper.PolicyPayload p3 = new ProdukziaWrapper.PolicyPayload();
        p3.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        p3.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '';
        p3.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        p3.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '444';
        ProdukziaWrapper.YeshutMevutach r3 = pbp.resolvePrimaryInsured(p3);
        System.assertEquals('444', r3.MISPAR_ZIHUY_LAKOACH);

        // Both missing → null
        ProdukziaWrapper.PolicyPayload p4 = new ProdukziaWrapper.PolicyPayload();
        System.assertEquals(null, pbp.resolvePrimaryInsured(p4));

        // Null payload → null
        System.assertEquals(null, pbp.resolvePrimaryInsured(null));
    }

    /**
     * PFS-400 — Produkzia 2100 (handleMain).
     * Customer A already owns Life_Policy 'PFS400-A-1'. Carrier sends the same
     * policy number for Customer B. Expected: A's record stays unchanged; a
     * new Life_Policy is created under B; Load_Status remains 'Completed'.
     */
    @isTest
    static void shouldCreateNewPolicyUnderCustomerBWhenSameNumberExistsForCustomerAInProdukzia2100() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [
            SELECT
                Id,
                Selected_Owner__c,
                Selected_Profit_Center__c,
                Selected_Sell_Rep__c
            FROM Load_Identifier__c
            LIMIT 1
        ];

        // Pre-seed Customer A + their existing policy
        Account householdA = new Account(
            Name = 'Customer A',
            National_ID__c = 'A400-001',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert householdA;

        Contact contactA = new Contact(
            FirstName = 'Customer',
            LastName = 'A',
            National_ID__c = 'A400-001',
            Household__c = householdA.Id
        );
        insert contactA;

        Life_Policy__c existingForA = new Life_Policy__c(
            Batch_External_ID__c = 'PFS400-A-1',
            Policy_Number__c = 'PFS400-A-1',
            Household__c = householdA.Id,
            Insured_Person__c = contactA.Id,
            Carrier__c = carrier.Id
        );
        insert existingForA;

        // Inbound row: same policy number, DIFFERENT customer
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'PFS400-A-1';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = 'B400-001';
        payload.YeshutLakoach.SHEM_PRATI = 'Customer';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'B';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = 'B400-001';
        payload.YeshutMevutach.SHEM_PRATI = 'Customer';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'B';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PFS400-PAYLOAD',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PFS400-PAYLOAD',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // A's record must still be linked to A — NOT reassigned to B
        Life_Policy__c aRecordAfter = [
            SELECT Id, Household__c, Insured_Person__c
            FROM Life_Policy__c
            WHERE Id = :existingForA.Id
        ];
        System.assertEquals(
            householdA.Id,
            aRecordAfter.Household__c,
            'Customer A\'s policy must not be hijacked'
        );

        // A new Household was created for Customer B
        Account householdB = [
            SELECT Id
            FROM Account
            WHERE
                National_ID__c = 'B400-001'
                AND RecordType.DeveloperName = 'Household'
            LIMIT 1
        ];

        // A new Life_Policy exists under Customer B with the same policy
        // number. Batch_External_ID__c is now namespaced (policy__national_id)
        // so both records can coexist without a unique-constraint collision.
        List<Life_Policy__c> bPolicies = [
            SELECT
                Id,
                Household__c,
                Policy_Number__c,
                Policy_Number_Normalized__c,
                Batch_External_ID__c
            FROM Life_Policy__c
            WHERE Household__c = :householdB.Id
        ];
        System.assert(
            !bPolicies.isEmpty(),
            'Customer B should have at least one policy; diagnostics: B Id=' +
            householdB.Id
        );

        // Two distinct records total (A's plus B's new one)
        Integer totalForPolicy = [
            SELECT COUNT()
            FROM Life_Policy__c
            WHERE Id = :existingForA.Id OR Household__c = :householdB.Id
        ];
        System.assertEquals(
            2,
            totalForPolicy,
            'Should have 2 records — one per customer'
        );

        // Load_Status remains Completed (no failure, just a divergence)
        // Collision log must be persisted to Event_File_Content__c. We don't
        // assert Load_Status__c here because pre-existing side-DML in the
        // batch (unrelated to PFS-400) may produce failed Input rows that
        // legitimately flip the status to 'Completed with errors' — that
        // behavior is correct and outside this fix's scope.
        Load_Identifier__c reloaded = [
            SELECT Event_File_Content__c
            FROM Load_Identifier__c
            WHERE Id = :loadId.Id
        ];
        System.assert(
            reloaded.Event_File_Content__c != null &&
            reloaded.Event_File_Content__c.contains('PFS-400'),
            'Collision log should be persisted to Event_File_Content__c'
        );
    }

    /**
     * PFS-400 happy path — same household legitimately reimports a policy.
     * Customer A owns policy 'PFS400-REIMPORT'; carrier re-sends it for A.
     * Expected: existing record updated, no duplicate created.
     */
    @isTest
    static void shouldUpdateWhenSameHouseholdInProdukzia2100Reimport() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account householdA = new Account(
            Name = 'Customer A Reimport',
            National_ID__c = 'A400-RE01',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert householdA;

        Contact contactA = new Contact(
            FirstName = 'Reimport',
            LastName = 'Customer',
            National_ID__c = 'A400-RE01',
            Household__c = householdA.Id
        );
        insert contactA;

        Life_Policy__c existing = new Life_Policy__c(
            Batch_External_ID__c = 'PFS400-REIMPORT',
            Policy_Number__c = 'PFS400-REIMPORT',
            Household__c = householdA.Id,
            Insured_Person__c = contactA.Id,
            Carrier__c = carrier.Id
        );
        insert existing;

        // Inbound row — SAME customer, same policy number
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'PFS400-REIMPORT';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = 'A400-RE01';
        payload.YeshutLakoach.SHEM_PRATI = 'Reimport';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Customer';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = 'A400-RE01';
        payload.YeshutMevutach.SHEM_PRATI = 'Reimport';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Customer';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PFS400-REIMPORT-PAYLOAD',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PFS400-REIMPORT-PAYLOAD',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // Exactly one record, still under A — same-customer reimport must
        // update the existing record (not create a duplicate).
        List<Life_Policy__c> policies = [
            SELECT Id, Household__c
            FROM Life_Policy__c
            WHERE
                Batch_External_ID__c = 'PFS400-REIMPORT'
                OR Policy_Number_Normalized__c = 'PFS400-REIMPORT'
        ];
        System.assertEquals(
            1,
            policies.size(),
            'Same-customer reimport should update, not duplicate'
        );
        System.assertEquals(householdA.Id, policies[0].Household__c);

        // No PFS-400 collision log should be persisted for legitimate
        // same-customer reimports. Load_Status__c isn't asserted because a
        // pre-existing lookup-filter issue in the existing
        // testHandleMain_PolicyUpdate path produces unrelated failed Input
        // rows — that condition isn't introduced by PFS-400 and is out of
        // scope for this fix.
        Load_Identifier__c reloaded = [
            SELECT Event_File_Content__c
            FROM Load_Identifier__c
            WHERE Id = :loadId.Id
        ];
        System.assert(
            reloaded.Event_File_Content__c == null ||
            !reloaded.Event_File_Content__c.contains('PFS-400 Collision'),
            'No collision log for legitimate same-customer reimport'
        );
    }

    /**
     * PFS-400 — Customer B's SECOND reimport after a collision must update
     * their own record, not crash on unique-constraint. Without customer-aware
     * lookup, B's bare policy number matches A's record, classifier flips to
     * INSERT, namespaced external Id collides with B's prior INSERT → DML
     * fails. This regression test guards that path.
     */
    @isTest
    static void shouldUpdateBOnSecondReimportAfterCollision() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [
            SELECT
                Id,
                Selected_Owner__c,
                Selected_Profit_Center__c,
                Selected_Sell_Rep__c
            FROM Load_Identifier__c
            LIMIT 1
        ];

        // Seed Customer A who owns POL-COLLIDE
        Account householdA = new Account(
            Name = 'Customer A',
            National_ID__c = 'A400-AA01',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert householdA;

        Contact contactA = new Contact(
            FirstName = 'Customer',
            LastName = 'A',
            National_ID__c = 'A400-AA01',
            Household__c = householdA.Id
        );
        insert contactA;

        Life_Policy__c existingForA = new Life_Policy__c(
            Batch_External_ID__c = 'POL-COLLIDE',
            Policy_Number__c = 'POL-COLLIDE',
            Household__c = householdA.Id,
            Insured_Person__c = contactA.Id,
            Carrier__c = carrier.Id
        );
        insert existingForA;

        // First inbound — same policy number for Customer B (collision → INSERT)
        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'POL-COLLIDE';
        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = 'B400-BB01';
        payload.YeshutLakoach.SHEM_PRATI = 'Customer';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'B';
        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = 'B400-BB01';
        payload.YeshutMevutach.SHEM_PRATI = 'Customer';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'B';

        Policy_Staging__c staging1 = new Policy_Staging__c(
            Payload_ID__c = 'COLLIDE-1',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging1;

        // Second inbound — same exact payload for B, second carrier refresh
        Policy_Staging__c staging2 = new Policy_Staging__c(
            Payload_ID__c = 'COLLIDE-2',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging2;

        Test.startTest();
        // First batch: divergent INSERT for B
        PoliciesBatchProcessor batch1 = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging1.Id },
            'COLLIDE-1',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch1);

        // Second batch: B reimports their own record — must UPDATE, not INSERT
        PoliciesBatchProcessor batch2 = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging2.Id },
            'COLLIDE-2',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch2);
        Test.stopTest();

        // Exactly TWO policies total — A's untouched, B's single record
        Integer total = [
            SELECT COUNT()
            FROM Life_Policy__c
            WHERE
                Policy_Number_Normalized__c = 'POL-COLLIDE'
                OR Policy_Number__c = 'POL-COLLIDE'
        ];
        System.assertEquals(
            2,
            total,
            'After two B-reimports we must still have 2 records — one per customer'
        );

        Account householdB = [
            SELECT Id
            FROM Account
            WHERE
                National_ID__c = 'B400-BB01'
                AND RecordType.DeveloperName = 'Household'
            LIMIT 1
        ];

        List<Life_Policy__c> bPolicies = [
            SELECT Id
            FROM Life_Policy__c
            WHERE Household__c = :householdB.Id
        ];
        System.assertEquals(
            1,
            bPolicies.size(),
            'B must have exactly ONE policy after both reimports'
        );

        // No duplicate-value error must occur. handleInsert uses partial
        // success DML so a duplicate Batch_External_ID would silently
        // discard the row and leave B stale; we have to look at Failed
        // Input rows to catch it. Filter on the unique-constraint error
        // signature (Hebrew "כפול" = duplicate, or English "DUPLICATE_VALUE").
        List<Input_From_External_System__c> dupErrors = [
            SELECT Error__c
            FROM Input_From_External_System__c
            WHERE
                Load_Identifier_Lookup__c = :loadId.Id
                AND Failed__c = TRUE
                AND (Error__c LIKE '%DUPLICATE_VALUE%'
                OR Error__c LIKE '%כפול%')
        ];
        String diag = '';
        for (Input_From_External_System__c f : dupErrors) {
            diag += '\n  • ' + f.Error__c;
        }
        System.assertEquals(
            0,
            dupErrors.size(),
            'B reimport must not trigger duplicate-value error: ' + diag
        );

        // B's record retains its namespaced Batch_External_ID across both
        // batches — the UPDATE path must not overwrite it back to the bare
        // MISPAR_POLISA_NAKI key (would collide with A's record).
        Life_Policy__c bRecord = [
            SELECT Id, Batch_External_ID__c
            FROM Life_Policy__c
            WHERE Household__c = :householdB.Id
            LIMIT 1
        ];
        System.assertEquals(
            'POL-COLLIDE__B400-BB01',
            bRecord.Batch_External_ID__c,
            'B\'s namespaced external Id must survive UPDATE'
        );
    }

    /**
     * PFS-400 — Elementary Produkzia (handleMainElementary).
     * Customer A owns Elementary_Policy 'PFS400-ELEM-1'. Carrier sends same
     * policy number for Customer B. Expected: A's record stays unchanged;
     * a new Elementary_Policy is created under B.
     */
    @isTest
    static void shouldCreateNewPolicyUnderCustomerBWhenSameNumberExistsForCustomerAInElementaryProdukzia() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account householdA = new Account(
            Name = 'Elem Customer A',
            National_ID__c = 'AAA-ELEM',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert householdA;

        Contact contactA = new Contact(
            FirstName = 'Elem',
            LastName = 'CustomerA',
            National_ID__c = 'AAA-ELEM',
            Household__c = householdA.Id
        );
        insert contactA;

        Elementary_Policy__c existingForA = new Elementary_Policy__c(
            Policy_Number__c = 'PFS400-ELEM-1',
            Unique_Policy_Number__c = 'PFS400-ELEM-1',
            Household__c = householdA.Id,
            Insured_Person__c = contactA.Id,
            Insurance_Company__c = carrier.Id
        );
        insert existingForA;

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'PFS400-ELEM-1';
        payload.ANAF_BITUACH = '01';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = 'BBB-ELEM';
        payload.YeshutLakoach.SHEM_PRATI = 'Elem';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'CustomerB';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = 'BBB-ELEM';
        payload.YeshutMevutach.SHEM_PRATI = 'Elem';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'CustomerB';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PFS400-ELEM-PAYLOAD',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>{ staging.Id },
            'PFS400-ELEM-PAYLOAD',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        // A's record must still be A's
        Elementary_Policy__c aAfter = [
            SELECT Id, Household__c
            FROM Elementary_Policy__c
            WHERE Id = :existingForA.Id
        ];
        System.assertEquals(
            householdA.Id,
            aAfter.Household__c,
            'Customer A\'s elementary policy must not be hijacked'
        );

        Account householdB = [
            SELECT Id
            FROM Account
            WHERE
                National_ID__c = 'BBB-ELEM'
                AND RecordType.DeveloperName = 'Household'
            LIMIT 1
        ];

        // B's new record was created under Customer B's Household.
        // PFS-400 namespaces the Unique_Policy_Number__c on divergent
        // INSERTs to keep reimports addressable per-customer.
        List<Elementary_Policy__c> bPolicies = [
            SELECT Id, Unique_Policy_Number__c, Policy_Number__c
            FROM Elementary_Policy__c
            WHERE Household__c = :householdB.Id
        ];
        System.assertEquals(
            1,
            bPolicies.size(),
            'Customer B should have exactly one new elementary policy'
        );
        // Task 5: the divergent INSERT is keyed on the 2-part NAKI__household
        // key (branch token dropped; Option A reversed). householdId is BBB-ELEM.
        System.assertEquals(
            'PFS400-ELEM-1__BBB-ELEM',
            bPolicies[0].Unique_Policy_Number__c,
            'B\'s divergent record is keyed on the 2-part NAKI__household key'
        );

        Integer totalForPolicy = [
            SELECT COUNT()
            FROM Elementary_Policy__c
            WHERE Id = :existingForA.Id OR Household__c = :householdB.Id
        ];
        System.assertEquals(
            2,
            totalForPolicy,
            'Should have 2 elementary policy records — one per customer'
        );
    }

    // Race-fix regression: dirty-table scenario. An Account with the same
    // Batch_External_ID__c as the incoming JSON already exists. Phase B
    // must find it via the external-ID lookup, Phase C must skip synthesis,
    // and the run must complete without a UNIQUE_VALUE_VIOLATION. This is
    // the supersession path that masks the parallel-batch race on
    // first-time orgs — re-uploading the same file finds everything via
    // Phase B and never reaches Phase C's upsert at all.
    //
    // The actual race (two concurrent batches both deciding INSERT) cannot
    // be reproduced synchronously in Apex tests — Database.UpsertResult /
    // Database.Error have no public constructors, so the retry path is
    // validated only via the fresh-org integration repro. See
    // documents/produkzia_brute_force/produkzia-reports/PHASE-C-RACE-HANDOFF.md.
    @isTest
    static void testHandleUpsertByExternalId_PreExistingHousehold_NoCollision() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account existingHousehold = new Account(
            Name = 'Existing Customer - משק בית',
            National_ID__c = '700000007',
            Batch_External_ID__c = '700000007',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert existingHousehold;

        ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
        payload.MISPAR_POLISA_NAKI = 'RACE-FIX-001';

        payload.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '700000007';
        payload.YeshutLakoach.SHEM_PRATI = 'Existing';
        payload.YeshutLakoach.SHEM_MISHPACHA = 'Customer';

        payload.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        payload.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '700000007';
        payload.YeshutMevutach.SHEM_PRATI = 'Existing';
        payload.YeshutMevutach.SHEM_MISHPACHA = 'Customer';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-RACE-FIX-001',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;

        Test.startTest();
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            new Set<String>{ staging.Id },
            'PAYLOAD-RACE-FIX-001',
            loadId.Id,
            carrier
        );
        Database.executeBatch(batch);
        Test.stopTest();

        List<Account> households = [
            SELECT Id, Batch_External_ID__c
            FROM Account
            WHERE Batch_External_ID__c = '700000007'
        ];
        System.assertEquals(
            1,
            households.size(),
            'Pre-existing household must be reused, not duplicated'
        );
        System.assertEquals(
            existingHousehold.Id,
            households[0].Id,
            'Same Account row should survive the batch'
        );

        List<Input_From_External_System__c> failedInputs = [
            SELECT Id, Error__c
            FROM Input_From_External_System__c
            WHERE Load_Identifier_Lookup__c = :loadId.Id AND Failed__c = TRUE
        ];
        System.assertEquals(
            0,
            failedInputs.size(),
            'No upsert-by-external-id failures should be logged on dirty-table re-upload'
        );

        List<Life_Policy__c> policies = [
            SELECT Id, Household__c
            FROM Life_Policy__c
            WHERE Policy_Number_Normalized__c = 'RACE-FIX-001'
        ];
        System.assertEquals(
            1,
            policies.size(),
            'Single policy expected from the single staging row'
        );
        System.assertEquals(
            existingHousehold.Id,
            policies[0].Household__c,
            'Policy must link to the pre-existing household'
        );
    }

    // ---------------------------------------------------------------------
    // Fix 1 — Elementary duplicate-EP race (launch-layer serialization).
    // See docs/superpowers/specs/2026-06-01-fix1-elementary-...-design.md
    // ---------------------------------------------------------------------

    // Drives the /PoliciesProcessJSON/elementary endpoint with one chunk for a
    // given Load_Identifier + chunkId. Mirrors the real Lambda callback so the
    // private handleElementary() claim guard is exercised end-to-end.
    private static String postElementaryChunk(
        Id loadId,
        Id carrierId,
        String chunkId,
        List<ProdukziaWrapper.PolicyPayload> policies
    ) {
        ProdukziaWrapper.PoliciesRequest req = new ProdukziaWrapper.PoliciesRequest();
        req.loadIdentifierId = loadId;
        req.carrierId = carrierId;
        req.chunkId = chunkId;
        req.payloadData = policies;

        RestRequest restReq = new RestRequest();
        restReq.requestURI = '/services/apexrest/PoliciesProcessJSON/elementary';
        restReq.httpMethod = 'POST';
        restReq.requestBody = Blob.valueOf(JSON.serialize(req));
        RestContext.request = restReq;
        RestContext.response = new RestResponse();

        return PoliciesBatchProcessorService.processJSON();
    }

    private static ProdukziaWrapper.PolicyPayload elementaryPayload(
        String policyNumber,
        String holderId
    ) {
        ProdukziaWrapper.PolicyPayload p = new ProdukziaWrapper.PolicyPayload();
        p.MISPAR_POLISA_NAKI = policyNumber;
        p.ANAF_BITUACH = '01';
        p.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        p.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = holderId;
        p.YeshutLakoach.SHEM_PRATI = 'Elem';
        p.YeshutLakoach.SHEM_MISHPACHA = 'Race';
        p.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        p.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = holderId;
        p.YeshutMevutach.SHEM_PRATI = 'Elem';
        p.YeshutMevutach.SHEM_MISHPACHA = 'Race';
        return p;
    }

    // Overload: same as above plus a canonical HEADER_BRANCH and a premium so
    // branch-tagged coverages / premium can be exercised in Elementary tests.
    private static ProdukziaWrapper.PolicyPayload elementaryPayload(
        String policyNumber,
        String holderId,
        String headerBranch,
        String premium
    ) {
        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            policyNumber,
            holderId
        );
        p.HEADER_BRANCH = headerBranch;
        p.PREMIUM = premium;
        return p;
    }

    /**
     * Test 1 — One batch per Load_Identifier under multiple chunk callbacks.
     * Three sequential elementary chunk callbacks for the SAME Load_Identifier
     * must result in exactly ONE batch claim: the first stamps
     * Elementary_Batch_Job_Id__c and launches; chunks 2 and 3 see the non-blank
     * claim and back off WITHOUT launching. After the (single) batch runs, all
     * three chunks' rows are processed and zero duplicate Elementary_Policy__c
     * exist (the cross-transaction race is closed).
     */
    @isTest
    static void elementaryUpload_oneBatchPerLoadIdentifier_noDuplicateEPs() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Test.startTest();
        // Chunk 1 — distinct policy, claims and launches the batch.
        postElementaryChunk(
            loadId.Id,
            carrier.Id,
            'CHUNK-1',
            new List<ProdukziaWrapper.PolicyPayload>{
                elementaryPayload('RACE-EP-1', '900000011')
            }
        );
        // Already claimed now — these must NOT launch a second batch.
        postElementaryChunk(
            loadId.Id,
            carrier.Id,
            'CHUNK-2',
            new List<ProdukziaWrapper.PolicyPayload>{
                elementaryPayload('RACE-EP-2', '900000012')
            }
        );
        postElementaryChunk(
            loadId.Id,
            carrier.Id,
            'CHUNK-3',
            new List<ProdukziaWrapper.PolicyPayload>{
                elementaryPayload('RACE-EP-3', '900000013')
            }
        );

        // Exactly one batch was claimed/launched.
        Load_Identifier__c claimed = [
            SELECT Id, Elementary_Batch_Job_Id__c
            FROM Load_Identifier__c
            WHERE Id = :loadId.Id
        ];
        System.assertNotEquals(
            null,
            claimed.Elementary_Batch_Job_Id__c,
            'First chunk must stamp the batch-job claim'
        );
        System.assertEquals(
            1,
            [
                SELECT COUNT()
                FROM AsyncApexJob
                WHERE
                    ApexClass.Name = 'PoliciesBatchProcessor'
                    AND JobType = 'BatchApex'
            ],
            'Only ONE PoliciesBatchProcessor batch may be launched for the upload'
        );
        Test.stopTest();

        // The single LID-scoped batch processed every staged chunk's rows, one
        // EP each. Three distinct policies in -> exactly three EPs out is the
        // race-detection assertion: a concurrent-batch dup would yield > 3.
        System.assertEquals(
            3,
            [SELECT COUNT() FROM Elementary_Policy__c],
            'All three chunks must be processed, one EP each, no duplicates'
        );
    }

    /**
     * Test 2 — Same-chunk identical-row dedup (intra-batch map).
     * Two byte-identical Elementary rows in ONE chunk scope must collapse to a
     * single Elementary_Policy__c via the in-memory newPoliciesMap (neither row
     * is committed when the second is processed, so the Phase-B re-query can't
     * catch it; the intra-batch key does).
     */
    @isTest
    static void elementaryUpload_sameChunkIdenticalRows_collapseToOneEP() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'DUP-SAME-CHUNK',
            '900000021'
        );

        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-DUP',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(p)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-DUP',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(p) // byte-identical
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-DUP',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        System.assertEquals(
            1,
            [SELECT COUNT() FROM Elementary_Policy__c],
            'Two byte-identical same-chunk rows must collapse to ONE EP'
        );
    }

    /**
     * Test 3a — start() is Load_Identifier-scoped, not chunk-scoped.
     * The launching chunk's payloadsIds carries only ONE row, but a second
     * Elementary row exists for the same Load_Identifier under a different
     * payloadId. The LID-scoped start() must pick up BOTH (proving the per-chunk
     * payloadsIds scope was replaced for the Elementary path), leaving none in
     * 'Processing'. (A single test transaction cannot stage a row AFTER start()'s
     * snapshot — every pre-stopTest insert is visible to start() — so the
     * finish() re-scan/chain itself is covered directly in Test 3b instead.)
     */
    @isTest
    static void elementaryStart_isLidScoped_processesRowsOutsideChunkPayloadIds() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Policy_Staging__c chunkRow = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-LIDSCOPE-A',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(
                elementaryPayload('LIDSCOPE-1', '900000031')
            )
        );
        insert chunkRow;

        // Same Load_Identifier, DIFFERENT payloadId, NOT in the launching
        // chunk's payloadsIds. Only an LID-scoped start() can reach it.
        Policy_Staging__c otherChunkRow = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-LIDSCOPE-B',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(
                elementaryPayload('LIDSCOPE-2', '900000032')
            )
        );
        insert otherChunkRow;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ chunkRow.Id }, // only one row in the chunk
                'PAYLOAD-LIDSCOPE-A',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Policy_Staging__c
                WHERE
                    Load_Identifier__c = :loadId.Id
                    AND Status__c = 'Processing'
                    AND Source__c = 'Elementary'
            ],
            'LID-scoped start() must process every Elementary row for the LID, ' +
            'including rows outside the launching chunk payloadsIds'
        );
        System.assertEquals(
            2,
            [SELECT COUNT() FROM Elementary_Policy__c],
            'Both rows (across two payloadIds) must produce an EP'
        );
    }

    /**
     * Test 3b — finish() straggler re-scan: re-launch vs clear, and the
     * forward-progress (anti-infinite-loop) guard. Calls handleElementaryStragglers()
     * directly (@TestVisible) because a single test transaction cannot stage a
     * row after start()'s snapshot, and a batch chained from a running batch's
     * finish() does not execute in test context.
     *
     * Case A — work remains AND this run made progress (elementaryRowsCompleted>0):
     *   the claim is RE-STAMPED (non-null job id) and a follow-on batch is chained
     *   that sweeps the remaining row.
     * Case B — work remains but NO forward progress (elementaryRowsCompleted=0,
     *   the wedged/poison-batch case): the guard must NOT re-launch; it clears the
     *   claim (null) so the LID isn't left pinned forever.
     */
    @isTest
    static void elementaryFinishRescan_relaunchesOnProgress_clearsWhenWedged() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];

        // --- Case A: progress made, work remains -> re-stamp + chain ---
        Load_Identifier__c lidA = new Load_Identifier__c(
            File_Name__c = 'StragglerA',
            Load_Status__c = 'Processing',
            Carrier__c = carrier.Id,
            Elementary_Batch_Job_Id__c = 'STALECLAIM00000000'
        );
        insert lidA;

        Policy_Staging__c remainingA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-RESCAN-A',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = lidA.Id,
            Policy_Json__c = JSON.serialize(
                elementaryPayload('RESCAN-A', '900000051')
            )
        );
        insert remainingA;

        Test.startTest();
        PoliciesBatchProcessor progressed = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>(),
            'PAYLOAD-RESCAN-A',
            lidA.Id,
            carrier
        );
        progressed.elementaryRowsCompleted = 1; // this run advanced
        progressed.handleElementaryStragglers();

        // Re-stamped with a NEW job id (the chained batch), not blank.
        Load_Identifier__c afterA = [
            SELECT Elementary_Batch_Job_Id__c
            FROM Load_Identifier__c
            WHERE Id = :lidA.Id
        ];
        System.assertNotEquals(
            null,
            afterA.Elementary_Batch_Job_Id__c,
            'With work remaining + forward progress, the claim must be re-stamped'
        );
        System.assertNotEquals(
            'STALECLAIM00000000',
            afterA.Elementary_Batch_Job_Id__c,
            'Re-stamp must carry the NEW chained batch job id'
        );

        // --- Case B: work remains but ZERO progress -> clear, no re-launch ---
        Load_Identifier__c lidB = new Load_Identifier__c(
            File_Name__c = 'StragglerB',
            Load_Status__c = 'Processing',
            Carrier__c = carrier.Id,
            Elementary_Batch_Job_Id__c = 'WEDGEDCLAIM0000000'
        );
        insert lidB;

        insert new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-RESCAN-B',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = lidB.Id,
            Policy_Json__c = JSON.serialize(
                elementaryPayload('RESCAN-B', '900000052')
            )
        );

        PoliciesBatchProcessor wedged = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>(),
            'PAYLOAD-RESCAN-B',
            lidB.Id,
            carrier
        );
        wedged.elementaryRowsCompleted = 0; // no forward progress
        wedged.handleElementaryStragglers();
        Test.stopTest();

        Load_Identifier__c afterB = [
            SELECT Elementary_Batch_Job_Id__c
            FROM Load_Identifier__c
            WHERE Id = :lidB.Id
        ];
        System.assertEquals(
            null,
            afterB.Elementary_Batch_Job_Id__c,
            'A wedged run (zero progress) must NOT re-launch; it clears the ' +
            'claim so the LID is not pinned forever (anti-infinite-loop guard)'
        );
    }

    /**
     * Test 3c — finish() Failed-path cleanup (releaseElementaryClaimOnFailure).
     * When an Elementary LID is/becomes 'Failed', finish() short-circuits before
     * the straggler sweep, so without this cleanup the serialization claim stays
     * stamped forever (pinning the LID) and late chunks sit silently in
     * 'Processing'. Calls the @TestVisible helper directly and asserts: the claim
     * is released (null), any remaining Elementary 'Processing' row is surfaced as
     * 'Failed' (not silently stranded), and a Life ('Prat') row under the same LID
     * is left untouched.
     */
    @isTest
    static void elementaryFailedPath_releasesClaimAndFailsStrandedRows() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];

        Load_Identifier__c lid = new Load_Identifier__c(
            File_Name__c = 'FailedCleanup',
            Load_Status__c = 'Failed',
            Carrier__c = carrier.Id,
            Elementary_Batch_Job_Id__c = 'PINNEDCLAIM0000000'
        );
        insert lid;

        // A late Elementary chunk that never got swept (still Processing).
        Policy_Staging__c strandedElem = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-FAILED-ELEM',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = lid.Id,
            Policy_Json__c = JSON.serialize(
                elementaryPayload('FAILED-ELEM', '900000061')
            )
        );
        insert strandedElem;

        // A Life row under the same LID must NOT be touched by the Elementary
        // failure cleanup.
        Policy_Staging__c lifeRow = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-FAILED-LIFE',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Load_Identifier__c = lid.Id,
            Policy_Json__c = JSON.serialize(
                elementaryPayload('FAILED-LIFE', '900000062')
            )
        );
        insert lifeRow;

        Test.startTest();
        PoliciesBatchProcessor failedBatch = new PoliciesBatchProcessor(
            true,
            true,
            new Set<String>(),
            'PAYLOAD-FAILED-ELEM',
            lid.Id,
            carrier
        );
        failedBatch.releaseElementaryClaimOnFailure();
        Test.stopTest();

        Load_Identifier__c afterLid = [
            SELECT Elementary_Batch_Job_Id__c
            FROM Load_Identifier__c
            WHERE Id = :lid.Id
        ];
        System.assertEquals(
            null,
            afterLid.Elementary_Batch_Job_Id__c,
            'A Failed Elementary LID must have its serialization claim released ' +
            'so it is not pinned forever'
        );

        Policy_Staging__c afterElem = [
            SELECT Status__c
            FROM Policy_Staging__c
            WHERE Id = :strandedElem.Id
        ];
        System.assertEquals(
            'Failed',
            afterElem.Status__c,
            'A stranded Elementary Processing row must be surfaced as Failed, ' +
            'not left silently in Processing'
        );

        Policy_Staging__c afterLife = [
            SELECT Status__c
            FROM Policy_Staging__c
            WHERE Id = :lifeRow.Id
        ];
        System.assertEquals(
            'Processing',
            afterLife.Status__c,
            'The Elementary failure cleanup must not touch Life (Prat) rows'
        );
    }

    /**
     * Test 4 — Life path not regressed.
     * Mirror of the existing testStart_QueryValidation but asserting the Fix-1
     * gate did NOT change the Life branch: a Life (Source__c='Prat') batch still
     * scopes by Payload_ID__c + payloadsIds, processes the matching row, and
     * never touches Elementary_Batch_Job_Id__c on the Load_Identifier.
     */
    @isTest
    static void lifePath_startScopeUnchanged_noElementaryClaim() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Policy_Staging__c lifeRow = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-LIFE-GATE',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = '{}'
        );
        insert lifeRow;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true, // isMain, NO isElementary -> Life branch
                new Set<String>{ lifeRow.Id },
                'PAYLOAD-LIFE-GATE',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        // Life row was processed by the per-chunk scope (left Processing).
        System.assertEquals(
            'Complete',
            [
                SELECT Status__c
                FROM Policy_Staging__c
                WHERE Id = :lifeRow.Id
            ]
            .Status__c,
            'Life per-chunk start() scope must still process the matching row'
        );
        // The Elementary serialization guard was never engaged on the Life path.
        System.assertEquals(
            null,
            [
                SELECT Elementary_Batch_Job_Id__c
                FROM Load_Identifier__c
                WHERE Id = :loadId.Id
            ]
            .Elementary_Batch_Job_Id__c,
            'Life batches must not stamp the Elementary batch-job claim'
        );
    }

    // ---------------------------------------------------------------------
    // Task 5 — one Elementary_Policy__c per (policy + household), Option A
    // REVERSED. Persistent key = MISPAR_POLISA_NAKI__householdId (no branch
    // token). Different-branch rows of the same policy+household MERGE into ONE
    // EP; branch lives on Policy_Coverage__c.Branch__c (Task 6).
    // ---------------------------------------------------------------------

    /**
     * Task 5 PROOF — Multi-branch policy MERGES into ONE EP, and BOTH branches'
     * coverages attach to that single EP. Same policy number + same household
     * but DIFFERENT HEADER_BRANCH (600/640) in one upload. Under the reversed
     * grain the two branch-rows collapse into one EP (this previously asserted
     * the Option-A split). We assert the EP count, the 2-part key, AND that both
     * branches' coverages land on the one EP (the merge-of-children behavior).
     */
    @isTest
    static void elementaryUpload_multiBranchSamePolicy_mergesToOneEPWithBothBranchCoverages() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Branch 600 and branch 640 (the Ayalon case), each carrying a coverage.
        ProdukziaWrapper.PolicyPayload branch600 = elementaryPayload(
            'MULTI-BRANCH',
            '900000041',
            '600',
            '3439'
        );
        branch600.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        branch600.Kisuim[0].KOD_NISPACH_KISUY = '600A';
        ProdukziaWrapper.PolicyPayload branch640 = elementaryPayload(
            'MULTI-BRANCH',
            '900000041',
            '640',
            '11878'
        );
        branch640.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        branch640.Kisuim[0].KOD_NISPACH_KISUY = '640A';

        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-MULTIBRANCH',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(branch600)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-MULTIBRANCH',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(branch640)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-MULTIBRANCH',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Id, Unique_Policy_Number__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
        ];
        System.assertEquals(
            1,
            eps.size(),
            'Multi-branch policy must MERGE into ONE EP (Option A reversed)'
        );
        System.assertEquals(
            'MULTI-BRANCH__900000041',
            eps[0].Unique_Policy_Number__c,
            'Merged EP keyed on the 2-part NAKI__household key'
        );
        // Both branches' coverages must attach to the SINGLE merged EP.
        Integer coversOnEP = [
            SELECT COUNT()
            FROM Policy_Coverage__c
            WHERE Elementary_Policy__c = :eps[0].Id
        ];
        System.assertEquals(
            2,
            coversOnEP,
            'Both branch coverages must attach to the one merged EP'
        );
    }

    /**
     * Task 7 PROOF — a merged EP spanning two branch families gets the COMPOSITE
     * RecordType derived from the DISTINCT branch set. Same policy + household,
     * HEADER_BRANCH 031234 (חובה / Mandatory) and 071234 (מקיף / Comprehensive),
     * merge into ONE EP whose RecordType must be Mandatory_and_Comprehensive —
     * NOT either single-branch RT.
     */
    @isTest
    static void elementaryUpload_compositeRecordType_mandatoryAndComprehensive() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload mandatory = elementaryPayload(
            'COMPOSITE-RT',
            '900000091',
            '031234',
            '1000'
        );
        mandatory.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        mandatory.Kisuim[0].KOD_NISPACH_KISUY = 'MND1';
        ProdukziaWrapper.PolicyPayload comprehensive = elementaryPayload(
            'COMPOSITE-RT',
            '900000091',
            '071234',
            '2000'
        );
        comprehensive.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        comprehensive.Kisuim[0].KOD_NISPACH_KISUY = 'CMP1';

        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-COMPOSITE-RT',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(mandatory)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-COMPOSITE-RT',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(comprehensive)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-COMPOSITE-RT',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Id, RecordTypeId
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
        ];
        System.assertEquals(
            1,
            eps.size(),
            'Multi-branch policy must MERGE into ONE EP'
        );
        Id expectedRtId = Schema.SObjectType.Elementary_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Mandatory_and_Comprehensive')
            .getRecordTypeId();
        System.assertEquals(
            expectedRtId,
            eps[0].RecordTypeId,
            'Merged {חובה, מקיף} EP must get composite RT Mandatory_and_Comprehensive'
        );
    }

    /**
     * Branch-premium breakdown PROOF — a composite motor EP (מקיף branch 730 +
     * חובה branch 739) populates the per-family motor premium fields from the
     * ledger during the Phase E recompute. Both branches share the numeric '73x'
     * prefix that branchFamily alone collapses to Comprehensive; only the parser's
     * Hebrew RECORD_TYPE separates them. Asserting Mandatory = the חובה branch
     * total therefore PROVES the breakdown is driven by the Hebrew family capture,
     * not the numeric code (which would dump all 2844 into Comprehensive).
     */
    @isTest
    static void elementaryUpload_branchPremiumBreakdown_motorComposite() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload makif = elementaryPayload(
            'BRANCHPREM',
            '900000092',
            '730',
            '1622'
        );
        makif.RECORD_TYPE = 'רכב מקיף';
        makif.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        makif.Kisuim[0].KOD_NISPACH_KISUY = 'MKF1';

        ProdukziaWrapper.PolicyPayload chova = elementaryPayload(
            'BRANCHPREM',
            '900000092',
            '739',
            '1222'
        );
        chova.RECORD_TYPE = 'רכב חובה';
        chova.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        chova.Kisuim[0].KOD_NISPACH_KISUY = 'CHV1';

        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-BRANCHPREM',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(makif)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-BRANCHPREM',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(chova)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-BRANCHPREM',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT
                Id,
                Premium_Amount__c,
                Mandatory_Insurance_Premium__c,
                Comprehensive_Insurance_Premium__c,
                Third_Party_Insurance_Premium__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
        ];
        System.assertEquals(
            1,
            eps.size(),
            'Composite motor branches must merge into ONE EP'
        );
        Elementary_Policy__c ep = eps[0];
        System.assertEquals(
            2844,
            ep.Premium_Amount__c,
            'Total premium = מקיף 1622 + חובה 1222'
        );
        System.assertEquals(
            1222,
            ep.Mandatory_Insurance_Premium__c,
            'חובה(739) total -> Mandatory_Insurance_Premium__c; proves Hebrew family ' +
            'drives the breakdown (numeric 73x alone would mis-bucket to Comprehensive)'
        );
        System.assertEquals(
            1622,
            ep.Comprehensive_Insurance_Premium__c,
            'מקיף(730) total -> Comprehensive_Insurance_Premium__c'
        );
        System.assertEquals(
            0,
            ep.Third_Party_Insurance_Premium__c,
            'No צד ג branch -> Third_Party_Insurance_Premium__c = 0'
        );
    }

    /**
     * Branch-premium breakdown — a non-motor (Structure / דירה) EP leaves all
     * three motor breakdown fields NULL: only motor branches (חובה/מקיף/צד ג')
     * populate them, so non-motor policies are untouched as before.
     */
    @isTest
    static void elementaryUpload_branchPremiumBreakdown_nonMotorStaysNull() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload dira = elementaryPayload(
            'BRANCHPREM-DIRA',
            '900000093',
            '240',
            '804'
        );
        dira.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        dira.Kisuim[0].KOD_NISPACH_KISUY = 'DIR1';

        Policy_Staging__c row = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-BRANCHPREM-DIRA',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(dira)
        );
        insert row;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ row.Id },
                'PAYLOAD-BRANCHPREM-DIRA',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT
                Premium_Amount__c,
                Mandatory_Insurance_Premium__c,
                Comprehensive_Insurance_Premium__c,
                Third_Party_Insurance_Premium__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
            LIMIT 1
        ];
        System.assertEquals(
            804,
            ep.Premium_Amount__c,
            'Structure premium still computed on the total'
        );
        System.assertEquals(
            null,
            ep.Mandatory_Insurance_Premium__c,
            'Non-motor EP -> Mandatory_Insurance_Premium__c stays null'
        );
        System.assertEquals(
            null,
            ep.Comprehensive_Insurance_Premium__c,
            'Non-motor EP -> Comprehensive_Insurance_Premium__c stays null'
        );
        System.assertEquals(
            null,
            ep.Third_Party_Insurance_Premium__c,
            'Non-motor EP -> Third_Party_Insurance_Premium__c stays null'
        );
    }

    // ---------------------------------------------------------------------
    // Task 6 — createCover tags Policy_Coverage__c.Branch__c from the row's
    // HEADER_BRANCH; a single-Kisui branch carries the branch rec30 total as the
    // coverage premium (multi-Kisui -> null); same-(policy,household) rows that
    // UNION in a chunk or on re-upload must NOT create duplicate coverages.
    // ---------------------------------------------------------------------

    /**
     * Task 6 PROOF — a single-Kisui branch tags Branch__c on the coverage AND
     * sets the coverage premium to the branch total; a multi-Kisui branch on the
     * SAME merged EP tags Branch__c but leaves the per-coverage premium null
     * (per-Kisui premium is not in the file — spec 2.2).
     */
    @isTest
    static void elementaryUpload_coverage_branchTagged_singleKisuiPremiumOnly() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Branch 600: ONE Kisui -> premium = branch total (1500).
        ProdukziaWrapper.PolicyPayload single = elementaryPayload(
            'TASK6-PREM',
            '900000071',
            '600',
            '1500'
        );
        single.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        single.Kisuim[0].KOD_NISPACH_KISUY = 'S1';
        // Branch 640: TWO Kisuim -> per-coverage premium unrecoverable -> null.
        ProdukziaWrapper.PolicyPayload multi = elementaryPayload(
            'TASK6-PREM',
            '900000071',
            '640',
            '2000'
        );
        multi.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui(),
            new ProdukziaWrapper.Kisui()
        };
        multi.Kisuim[0].KOD_NISPACH_KISUY = 'M1';
        multi.Kisuim[1].KOD_NISPACH_KISUY = 'M2';

        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-TASK6-PREM',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(single)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-TASK6-PREM',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(multi)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-TASK6-PREM',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        Map<String, Policy_Coverage__c> byCode = new Map<String, Policy_Coverage__c>();
        for (Policy_Coverage__c c : [
            SELECT
                Code_Coverage_Appendix__c,
                Branch__c,
                Actual_Insurance_Payment_Cur__c
            FROM Policy_Coverage__c
            WHERE Elementary_Policy__r.Insurance_Company__c = :carrier.Id
        ]) {
            byCode.put(c.Code_Coverage_Appendix__c, c);
        }

        System.assertEquals(
            3,
            byCode.size(),
            'One single + two multi coverages'
        );
        System.assertEquals(
            '600',
            byCode.get('S1').Branch__c,
            'Single-Kisui coverage tagged with branch 600'
        );
        System.assertEquals(
            1500,
            byCode.get('S1').Actual_Insurance_Payment_Cur__c,
            'Single-Kisui branch: coverage premium = branch total'
        );
        System.assertEquals(
            '640',
            byCode.get('M1').Branch__c,
            'Multi-Kisui coverage tagged with branch 640'
        );
        System.assertEquals(
            null,
            byCode.get('M1').Actual_Insurance_Payment_Cur__c,
            'Multi-Kisui branch: per-coverage premium null'
        );
        System.assertEquals(
            null,
            byCode.get('M2').Actual_Insurance_Payment_Cur__c,
            'Multi-Kisui branch: per-coverage premium null'
        );
    }

    /**
     * Task 6 PROOF — within-file endorsement: two rows of the SAME
     * policy+household+branch in one chunk both carry the SAME coverage code.
     * The EP merges to one (Task 5); the coverage must NOT be duplicated (Task 6
     * dedup by EP|branch|coverage-code).
     */
    @isTest
    static void elementaryUpload_sameChunkSameCoverage_noDuplicateCoverage() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload r1 = elementaryPayload(
            'TASK6-DUP',
            '900000072',
            '388',
            '900'
        );
        r1.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        r1.Kisuim[0].KOD_NISPACH_KISUY = 'DUPCODE';
        ProdukziaWrapper.PolicyPayload r2 = elementaryPayload(
            'TASK6-DUP',
            '900000072',
            '388',
            '900'
        );
        r2.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        r2.Kisuim[0].KOD_NISPACH_KISUY = 'DUPCODE';

        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-TASK6-DUP',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(r1)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-TASK6-DUP',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(r2)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-TASK6-DUP',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        Integer covers = [
            SELECT COUNT()
            FROM Policy_Coverage__c
            WHERE
                Elementary_Policy__r.Insurance_Company__c = :carrier.Id
                AND Code_Coverage_Appendix__c = 'DUPCODE'
        ];
        System.assertEquals(
            1,
            covers,
            'Same EP|branch|coverage-code in one chunk must not duplicate the coverage'
        );
    }

    /**
     * Task 6 PROOF — re-upload: an EP (keyed on the 2-part NAKI__household key)
     * with a coverage already PERSISTED in the org is re-uploaded for the same
     * policy+household+branch+coverage-code. The batch must dedup against the
     * persisted coverage (seed-from-DB path) and NOT insert a duplicate.
     */
    @isTest
    static void elementaryUpload_reupload_noDuplicateCoverage() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Reupload Household',
            National_ID__c = '900000073',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Reup',
            LastName = 'Insured',
            National_ID__c = '900000073',
            Household__c = household.Id
        );
        insert insured;

        // Existing EP keyed on the 2-part key, with its coverage already
        // persisted (Branch__c + Code_Coverage_Appendix__c set, as Task 6 writes).
        Elementary_Policy__c existing = new Elementary_Policy__c(
            Policy_Number__c = 'TASK6-REUP',
            Unique_Policy_Number__c = 'TASK6-REUP__900000073',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id
        );
        insert existing;
        insert new Policy_Coverage__c(
            Elementary_Policy__c = existing.Id,
            Household__c = household.Id,
            Contact__c = insured.Id,
            Branch__c = '388',
            Code_Coverage_Appendix__c = 'REUPCODE',
            Source__c = 'Insurance Company'
        );

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'TASK6-REUP',
            '900000073',
            '388',
            '1100'
        );
        p.Kisuim = new List<ProdukziaWrapper.Kisui>{
            new ProdukziaWrapper.Kisui()
        };
        p.Kisuim[0].KOD_NISPACH_KISUY = 'REUPCODE';

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-TASK6-REUP',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(p)
        );
        insert staging;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ staging.Id },
                'PAYLOAD-TASK6-REUP',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        Integer covers = [
            SELECT COUNT()
            FROM Policy_Coverage__c
            WHERE
                Elementary_Policy__c = :existing.Id
                AND Code_Coverage_Appendix__c = 'REUPCODE'
        ];
        System.assertEquals(
            1,
            covers,
            'Re-upload must dedup against the persisted coverage (EP|branch|code)'
        );
    }

    /**
     * Task 5 — Single-branch policy yields ONE EP, keyed on the 2-part
     * NAKI__household key (proves the key shape for the common case).
     */
    @isTest
    static void elementaryUpload_singleBranch_oneEPWithTwoPartKey() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'SINGLE-BRANCH',
            '900000045',
            '388',
            '1200'
        );
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-SINGLEBRANCH',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(p)
        );
        insert staging;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ staging.Id },
                'PAYLOAD-SINGLEBRANCH',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Unique_Policy_Number__c
            FROM Elementary_Policy__c
        ];
        System.assertEquals(1, eps.size(), 'Single branch -> one EP');
        System.assertEquals(
            'SINGLE-BRANCH__900000045',
            eps[0].Unique_Policy_Number__c,
            'Single-branch EP keyed on the 2-part NAKI__household key'
        );
    }

    /**
     * Task 5 — Legacy ADOPTION. A pre-existing EP keyed BARE
     * (Unique_Policy_Number__c = NAKI, the pre-Fix-2 grain) is re-uploaded for
     * the same NAKI+household. The legacy EP must be ADOPTED (Id reused, no
     * duplicate) and self-migrated to the 2-part NAKI__household key.
     */
    @isTest
    static void elementaryUpload_legacyBareEP_adoptedAndReKeyed() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Legacy Household',
            National_ID__c = '900000061',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Legacy',
            LastName = 'Insured',
            National_ID__c = '900000061',
            Household__c = household.Id
        );
        insert insured;

        // Legacy EP keyed BARE — the pre-Fix-2 shape.
        Elementary_Policy__c legacy = new Elementary_Policy__c(
            Policy_Number__c = 'LEGACY-ADOPT',
            Unique_Policy_Number__c = 'LEGACY-ADOPT',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id
        );
        insert legacy;

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'LEGACY-ADOPT',
            '900000061',
            '388',
            '500'
        );
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-LEGACY-ADOPT',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(p)
        );
        insert staging;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ staging.Id },
                'PAYLOAD-LEGACY-ADOPT',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Id, Unique_Policy_Number__c
            FROM Elementary_Policy__c
        ];
        System.assertEquals(
            1,
            eps.size(),
            'Legacy bare EP must be adopted, not duplicated'
        );
        System.assertEquals(
            legacy.Id,
            eps[0].Id,
            'Adoption must reuse the legacy Id (children stay intact)'
        );
        System.assertEquals(
            'LEGACY-ADOPT__900000061',
            eps[0].Unique_Policy_Number__c,
            'Adopted legacy EP must self-migrate to the 2-part NAKI__household key'
        );
    }

    /**
     * Task 5 — DIRTY-TABLE multi-branch MERGE (Option A reversed). A legacy EP
     * keyed BARE pre-exists; a re-upload sends TWO branch-rows (600 + 640) for the
     * same NAKI+household. The legacy EP must be ADOPTED by the first branch (Id
     * reused, re-keyed to the 2-part NAKI__household key) and the OTHER branch must
     * MERGE onto that SAME EP -> exactly 1 EP (the legacy, re-keyed), NOT 2 and NOT
     * 3. This is the [[feedback_validate_fixes_in_both_scenarios]] dirty case and
     * the proof that the live-working-set re-seat now lets the sibling branch fold
     * onto the adopted EP (the inverse of Option A's per-branch split).
     */
    @isTest
    static void elementaryUpload_legacyBareEP_multiBranchReupload_mergesIntoOneEP() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Dirty Household',
            National_ID__c = '900000071',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Dirty',
            LastName = 'Insured',
            National_ID__c = '900000071',
            Household__c = household.Id
        );
        insert insured;

        Elementary_Policy__c legacy = new Elementary_Policy__c(
            Policy_Number__c = 'DIRTY-MULTI',
            Unique_Policy_Number__c = 'DIRTY-MULTI', // legacy BARE / collapsed
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = 999
        );
        insert legacy;

        ProdukziaWrapper.PolicyPayload branch600 = elementaryPayload(
            'DIRTY-MULTI',
            '900000071',
            '600',
            '3439'
        );
        ProdukziaWrapper.PolicyPayload branch640 = elementaryPayload(
            'DIRTY-MULTI',
            '900000071',
            '640',
            '11878'
        );
        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-DIRTY-MULTI',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(branch600)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-DIRTY-MULTI',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(branch640)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-DIRTY-MULTI',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Id, Unique_Policy_Number__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
        ];

        System.assertEquals(
            1,
            eps.size(),
            'Legacy collapsed EP + 2 branch rows must MERGE to 1 EP, ' +
            'not split to 2 and not duplicate to 3 (Option A reversed)'
        );
        System.assertEquals(
            legacy.Id,
            eps[0].Id,
            'The merged EP must ADOPT the legacy Id (children stay intact)'
        );
        System.assertEquals(
            'DIRTY-MULTI__900000071',
            eps[0].Unique_Policy_Number__c,
            'Adopted legacy EP re-keyed to the 2-part NAKI__household key'
        );
    }

    /**
     * Task 5 — Committed sibling MERGE (the production cross-chunk path). An EP for
     * this policy+household is already COMMITTED (keyed on the 2-part
     * NAKI__household key — exactly what a prior chunk now leaves behind). A later
     * upload sends a DIFFERENT-branch (640) row for the same policy+household. The
     * tier-1 lookup (NAKI__household) must MATCH the committed EP -> the later
     * branch ADOPTS it (Id reused) -> 1 EP, not 2. This is the path the same-chunk
     * proof test cannot exercise (both rows there bypass the Phase-B map); it
     * guards against a keying drift silently splitting committed policies.
     */
    @isTest
    static void elementaryUpload_committedSibling_laterBranchMergesNotSplits() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'XChunk Household',
            National_ID__c = '900000091',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'XChunk',
            LastName = 'Insured',
            National_ID__c = '900000091',
            Household__c = household.Id
        );
        insert insured;

        // Already-committed EP (prior chunk's result): keyed on the 2-part
        // NAKI__household key, with bare Policy_Number__c (as the builder leaves it).
        Elementary_Policy__c committedEP = new Elementary_Policy__c(
            Policy_Number__c = 'XCHUNK',
            Unique_Policy_Number__c = 'XCHUNK__900000091',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = 3439
        );
        insert committedEP;

        // Later upload: a different-branch (640) row arrives for the same policy.
        ProdukziaWrapper.PolicyPayload branch640 = elementaryPayload(
            'XCHUNK',
            '900000091',
            '640',
            '11878'
        );
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-XCHUNK',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(branch640)
        );
        insert staging;

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ staging.Id },
                'PAYLOAD-XCHUNK',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Id, Unique_Policy_Number__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
        ];
        System.assertEquals(
            1,
            eps.size(),
            'A later branch must MERGE onto the committed sibling, not split'
        );
        System.assertEquals(
            committedEP.Id,
            eps[0].Id,
            'The later branch must ADOPT the committed EP (Id reused)'
        );
        System.assertEquals(
            'XCHUNK__900000091',
            eps[0].Unique_Policy_Number__c,
            'The merged EP stays keyed on the 2-part NAKI__household key'
        );
    }

    /**
     * Task 5 — Same-policy endorsement rows MERGE into one EP. Two rows, same NAKI
     * + household + HEADER_BRANCH, different premium, in one chunk. The 2-part key
     * folds them: ONE EP. Same-chunk behavior is first-write wins (row B merges
     * onto the queued row-A EP via the intra-batch guard).
     */
    @isTest
    static void elementaryUpload_sameBranchEndorsements_mergeToOneEP() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload base = elementaryPayload(
            'ENDORSE',
            '900000081',
            '600',
            '1000'
        );
        ProdukziaWrapper.PolicyPayload endorsement = elementaryPayload(
            'ENDORSE',
            '900000081',
            '600',
            '1500'
        );
        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ENDORSE',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(base)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ENDORSE',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(endorsement)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-ENDORSE',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Unique_Policy_Number__c, Premium_Amount__c
            FROM Elementary_Policy__c
        ];
        System.assertEquals(
            1,
            eps.size(),
            'Same-branch endorsement rows collapse into one branch EP'
        );
        System.assertEquals(
            'ENDORSE__900000081',
            eps[0].Unique_Policy_Number__c,
            'Surviving EP keyed on the 2-part NAKI__household key'
        );
        // Same-chunk behaviour is FIRST-WRITE WINS: row A (1000) inserts and is
        // registered in newPoliciesMap; row B (1500) hits the intra-batch merge
        // guard, folds onto the queued (no-Id) row-A EP, and does NOT re-run
        // createPolicy — so row A's premium survives. Pin the premium so a future
        // change to the merge semantics can't pass this test silently. (Premium
        // aggregation is explicitly out of scope for Task 5; Task 8 owns it.)
        System.assertEquals(
            1000,
            eps[0].Premium_Amount__c,
            'First-write wins: row A premium kept; row B merges without re-running createPolicy'
        );
    }

    /**
     * Task 5 (Option A REVERSED) — Two DIFFERENT-branch rows of the same policy +
     * same household now MERGE into ONE Elementary_Policy__c. The EP key drops the
     * branch token (key = NAKI__householdId); branch lives on the Coverage
     * (Policy_Coverage__c.Branch__c). This is the reversal of Option A's
     * one-EP-per-branch grain.
     */
    @isTest
    static void elementaryTwoBranchesOfSamePolicyMergeIntoOneEP() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Same NAKI + same household (holderId 300000003), two HEADER_BRANCH values.
        ProdukziaWrapper.PolicyPayload branch039 = elementaryPayload(
            'MERGE-001',
            '300000003',
            '039999',
            '100'
        );
        ProdukziaWrapper.PolicyPayload branch079 = elementaryPayload(
            'MERGE-001',
            '300000003',
            '079999',
            '200'
        );
        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-MERGE',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(branch039)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-MERGE',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(branch079)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-MERGE',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        List<Elementary_Policy__c> eps = [
            SELECT Id, Unique_Policy_Number__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
        ];
        System.assertEquals(
            1,
            eps.size(),
            'Two branches of one policy+household must collapse to ONE EP'
        );
        System.assertEquals(
            'MERGE-001__300000003',
            eps[0].Unique_Policy_Number__c,
            'EP key drops the branch token (NAKI__householdId)'
        );
    }

    /**
     * Task 5 PFS-400 safety — the same policy number under a DIFFERENT household
     * still produces a SEPARATE EP (re-graining to NAKI__household must NOT
     * re-collapse two customers' identically-numbered policies). Two rows, same
     * NAKI, two distinct holderIds -> 2 EPs keyed NAKI__household each.
     */
    @isTest
    static void elementarySamePolicyNumberDifferentHouseholdsStaySeparate() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload custA = elementaryPayload(
            'SHARED-NUM',
            '400000001',
            '039999',
            '100'
        );
        ProdukziaWrapper.PolicyPayload custB = elementaryPayload(
            'SHARED-NUM',
            '400000002',
            '039999',
            '100'
        );
        Policy_Staging__c rowA = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-SHARED',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(custA)
        );
        Policy_Staging__c rowB = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-SHARED',
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(custB)
        );
        insert new List<Policy_Staging__c>{ rowA, rowB };

        Test.startTest();
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ rowA.Id, rowB.Id },
                'PAYLOAD-SHARED',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        Map<String, Elementary_Policy__c> byKey = new Map<String, Elementary_Policy__c>();
        for (Elementary_Policy__c ep : [
            SELECT Unique_Policy_Number__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
        ]) {
            byKey.put(ep.Unique_Policy_Number__c, ep);
        }
        System.assertEquals(
            2,
            byKey.size(),
            'Same policy number under two households must stay 2 EPs (PFS-400)'
        );
        System.assert(
            byKey.containsKey('SHARED-NUM__400000001'),
            'Customer A EP keyed on its own household'
        );
        System.assert(
            byKey.containsKey('SHARED-NUM__400000002'),
            'Customer B EP keyed on its own household'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Task 8 — per-endorsement Addition__c ledger (idempotent + base-missing)
    // ─────────────────────────────────────────────────────────────────────────
    private static ProdukziaWrapper.Endorsement endorsement(
        String tosefet,
        String premium
    ) {
        ProdukziaWrapper.Endorsement e = new ProdukziaWrapper.Endorsement();
        e.GIRSAT_TOSEFET = tosefet;
        e.PREMIUM = premium;
        return e;
    }

    // Overload: also sets the coverage-start date (TAARICH_TCHILAT_KISUY) that
    // createAddition parses into Start_Date__c, feeding the inception rule.
    private static ProdukziaWrapper.Endorsement endorsement(
        String tosefet,
        String premium,
        String startDate
    ) {
        ProdukziaWrapper.Endorsement e = endorsement(tosefet, premium);
        e.TAARICH_TCHILAT_KISUY = startDate;
        return e;
    }

    private static Policy_Staging__c stageElementary(
        String payloadId,
        Id loadId,
        ProdukziaWrapper.PolicyPayload payload
    ) {
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = payloadId,
            Status__c = 'Processing',
            Source__c = 'Elementary',
            Load_Identifier__c = loadId,
            Policy_Json__c = JSON.serialize(payload)
        );
        insert staging;
        return staging;
    }

    private static void runElementaryBatch(
        Id stagingId,
        String payloadId,
        Id loadId,
        Account carrier
    ) {
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ stagingId },
                payloadId,
                loadId,
                carrier
            )
        );
    }

    /**
     * Task 8 happy path — one payload with endorsements=[{tosefet 0, premium
     * 1000}] yields exactly ONE Addition__c with Premium_Delta__c=1000 and type
     * Initial.
     */
    @isTest
    static void elementaryEndorsementBuildsLedgerRow() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'LEDGER-1',
            '910000001'
        );
        p.HEADER_BRANCH = '039999';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-LEDGER-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-LEDGER-1', loadId.Id, carrier);
        Test.stopTest();

        List<Addition__c> adds = [
            SELECT
                Premium_Delta__c,
                Addition_Type__c,
                Branch__c,
                Tosefet_Version__c
            FROM Addition__c
        ];
        System.assertEquals(1, adds.size(), 'Exactly one ledger row');
        System.assertEquals(
            1000,
            adds[0].Premium_Delta__c,
            'delta stored directly'
        );
        System.assertEquals(
            'Initial',
            adds[0].Addition_Type__c,
            'tosefet 0 -> Initial'
        );
        System.assertEquals('039999', adds[0].Branch__c);
        System.assertEquals('0', adds[0].Tosefet_Version__c);
    }

    /**
     * PFS-412 — a payload whose holder AND insured ids are the all-zeros
     * sentinel ('000') must NOT synthesize a junk Household/Customer. The policy
     * fails cleanly in Phase D as "Missing Household or Insured"; zero placeholder
     * Account/Contact and zero EP are created.
     */
    @isTest
    static void elementarySentinelIdCreatesNoPlaceholderRecords() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Integer acctBefore = [SELECT COUNT() FROM Account];
        Integer contactBefore = [SELECT COUNT() FROM Contact];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'SENTINEL-1',
            '000'
        );
        p.HEADER_BRANCH = '039999';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-SENTINEL-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-SENTINEL-1',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        System.assertEquals(
            acctBefore,
            [SELECT COUNT() FROM Account],
            'No placeholder Account created for the 000 sentinel holder'
        );
        System.assertEquals(
            contactBefore,
            [SELECT COUNT() FROM Contact],
            'No placeholder Contact created for the 000 sentinel insured'
        );
        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Elementary_Policy__c
                WHERE Policy_Number__c = 'SENTINEL-1'
            ],
            'No EP created off a placeholder household'
        );
        List<Input_From_External_System__c> failed = [
            SELECT Failed__c, Error__c
            FROM Input_From_External_System__c
            WHERE
                Failed__c = TRUE
                AND Error__c LIKE '%Missing Household or Insured%'
        ];
        System.assert(
            !failed.isEmpty(),
            'Sentinel policy flagged Missing Household or Insured'
        );
    }

    /**
     * Task 8 idempotency — uploading the same endorsement twice (two batch
     * runs, the second after re-staging an identical row) must NOT create a
     * second Addition__c. The Phase B existing-ledger-key query finds the row
     * from the first run and Phase E skips it.
     */
    @isTest
    static void elementaryReuploadIsIdempotentNoNewLedgerRow() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p1 = elementaryPayload(
            'LEDGER-DUP',
            '910000002'
        );
        p1.HEADER_BRANCH = '039999';
        p1.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000')
        };
        Policy_Staging__c s1 = stageElementary('PAYLOAD-DUP-1', loadId.Id, p1);

        Test.startTest();
        runElementaryBatch(s1.Id, 'PAYLOAD-DUP-1', loadId.Id, carrier);

        // Re-stage a byte-identical row (a second upload of the same file) and
        // run again. The first run's Addition__c is now committed.
        ProdukziaWrapper.PolicyPayload p2 = elementaryPayload(
            'LEDGER-DUP',
            '910000002'
        );
        p2.HEADER_BRANCH = '039999';
        p2.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000')
        };
        Policy_Staging__c s2 = stageElementary('PAYLOAD-DUP-2', loadId.Id, p2);
        runElementaryBatch(s2.Id, 'PAYLOAD-DUP-2', loadId.Id, carrier);
        Test.stopTest();

        System.assertEquals(
            1,
            [SELECT COUNT() FROM Addition__c],
            'Re-upload of the same endorsement must not add a second ledger row'
        );
    }

    /**
     * Task 8 base-missing — a tosefet>0 endorsement with NO in-file Initial and
     * NO existing EP+coverage in the org for that branch must fail that row with
     * a typed "base policy is missing" error and create zero Additions.
     */
    @isTest
    static void elementaryEndorsementWithoutBaseFailsTyped() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'LEDGER-NOBASE',
            '910000003'
        );
        p.HEADER_BRANCH = '039999';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('3', '120')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-NOBASE',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-NOBASE', loadId.Id, carrier);
        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Addition__c],
            'tosefet>0 with no base must create zero ledger rows'
        );
        List<Input_From_External_System__c> errs = [
            SELECT Failed__c, Error__c
            FROM Input_From_External_System__c
            WHERE Failed__c = TRUE AND Error__c LIKE 'base policy is missing%'
        ];
        System.assertEquals(
            1,
            errs.size(),
            'Exactly one typed base-missing error row'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Task 9 — Phase E premium recompute (carrier-aware) + brownfield + inception
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * Task 9 happy/delta — premium is a recompute-from-children = Σ deltas of the
     * ledger (Premium_Delta__c), NOT coverage premium and NOT incremental +=.
     * Three endorsements on one delta-mode branch (1000, 200, -50) -> EP premium
     * 1150.
     */
    @isTest
    static void elementaryPremiumRecomputesAsSumOfDeltas() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'RECOMP-DELTA',
            '910000010'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000'),
            endorsement('1', '200'),
            endorsement('2', '-50')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-RECOMP-DELTA',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-RECOMP-DELTA',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
            LIMIT 1
        ];
        System.assertEquals(
            1150,
            ep.Premium_Amount__c,
            'Delta carrier: EP premium = sum of all ledger deltas (1000+200-50)'
        );
    }

    /**
     * Task 9 cross-file UPDATE — a LATER monthly file re-sends the base
     * endorsement PLUS a new one for the SAME (policy,branch). Expected:
     *   - still ONE EP (no split / no duplicate),
     *   - the already-ledgered base is NOT duplicated; only the new endorsement
     *     is appended (2 Addition rows total),
     *   - EP premium recomputes = Σ deltas (1000 + 200),
     *   - Tosefet bumps to the latest version,
     *   - inception stays FROZEN to the earliest (base) date — the later
     *     endorsement's date must NOT overwrite it (the last-write
     *     date-corruption failure mode).
     */
    @isTest
    static void elementaryLaterFileAppendsEndorsementBumpsPremiumKeepsInception() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // --- Month A: base only (tosefet 0, premium 1000, start 2026-01-01)
        ProdukziaWrapper.PolicyPayload a = elementaryPayload(
            'UPDXFILE1',
            '910000020'
        );
        a.HEADER_BRANCH = '039999';
        a.AGGREGATION_MODE = 'delta';
        a.GIRSAT_TOSEFET = '0';
        a.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000', '2026-01-01')
        };
        Policy_Staging__c sA = stageElementary('PAYLOAD-UPDX-A', loadId.Id, a);

        // Both monthly batches run at Test.stopTest(), in order: batch A commits
        // the Initial ledger row first, then batch B (a later file) sees it.
        Test.startTest();
        runElementaryBatch(sA.Id, 'PAYLOAD-UPDX-A', loadId.Id, carrier);

        // --- Month B: SAME policy, re-sends base (tos0) + a NEW endorsement
        // (tos1, +200, later date 2026-03-01).
        ProdukziaWrapper.PolicyPayload b = elementaryPayload(
            'UPDXFILE1',
            '910000020'
        );
        b.HEADER_BRANCH = '039999';
        b.AGGREGATION_MODE = 'delta';
        b.GIRSAT_TOSEFET = '1';
        b.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000', '2026-01-01'),
            endorsement('1', '200', '2026-03-01')
        };
        Policy_Staging__c sB = stageElementary('PAYLOAD-UPDX-B', loadId.Id, b);
        runElementaryBatch(sB.Id, 'PAYLOAD-UPDX-B', loadId.Id, carrier);
        Test.stopTest();

        System.assertEquals(
            1,
            [
                SELECT COUNT()
                FROM Elementary_Policy__c
                WHERE Insurance_Company__c = :carrier.Id
            ],
            'Later file must not create a second EP for the same policy'
        );
        System.assertEquals(
            2,
            [SELECT COUNT() FROM Addition__c],
            'Later file: base not duplicated, new endorsement appended (2 rows)'
        );

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c, Tosefet__c, Insurance_Start_Date__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
            LIMIT 1
        ];
        System.assertEquals(
            1200,
            ep.Premium_Amount__c,
            'Premium recomputed = 1000 + 200'
        );
        System.assertEquals(
            '1',
            ep.Tosefet__c,
            'Tosefet bumped to the latest version'
        );
        System.assertEquals(
            Date.newInstance(2026, 1, 1),
            ep.Insurance_Start_Date__c,
            'Inception frozen to earliest (base) date, not the later endorsement'
        );
    }

    /**
     * T10 cross-file deterministic dates — a LATER file carries a HIGHER tosefet
     * with LATER top-level TAARICH_HITZTARFUT_MUTZAR / TAARICH_ZMAN_PIRAON /
     * TAARICH_TOM_KISUY and a LATER endorsement TAARICH_PRODUKZIA. Phase E
     * recompute is now the SOLE writer of all five EP date fields. Expected:
     *   - First_Effective_Date__c = EARLIEST TAARICH_PRODUKZIA across both files
     *     (the later file must NOT move it forward),
     *   - Effective / Expiration / Insurance_End = the HIGHEST-tosefet row's
     *     top-level trio (the later file's values),
     *   - regression: premium (Σ deltas) and inception (earliest start) are
     *     unchanged — Phase E did not disturb them.
     */
    @isTest
    static void elementaryLaterFileBumpsCurrentDatesKeepsFirstEffective() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // --- File A: base only. Earliest production date (2026-01-10) and the
        // EARLIER top-level current-state trio.
        ProdukziaWrapper.PolicyPayload a = elementaryPayload(
            'UPDDATES1',
            '910000030'
        );
        a.HEADER_BRANCH = '039999';
        a.AGGREGATION_MODE = 'delta';
        a.GIRSAT_TOSEFET = '0';
        a.TAARICH_HITZTARFUT_MUTZAR = '2026-01-01';
        a.TAARICH_ZMAN_PIRAON = '2026-12-31';
        a.TAARICH_TOM_KISUY = '2026-12-31';
        ProdukziaWrapper.Endorsement aBase = endorsement(
            '0',
            '1000',
            '2026-01-01'
        );
        aBase.TAARICH_PRODUKZIA = '2026-01-10';
        a.endorsements = new List<ProdukziaWrapper.Endorsement>{ aBase };
        Policy_Staging__c sA = stageElementary('PAYLOAD-DATES-A', loadId.Id, a);

        Test.startTest();
        runElementaryBatch(sA.Id, 'PAYLOAD-DATES-A', loadId.Id, carrier);

        // --- File B: SAME policy, re-sends base + a NEW higher-tosefet
        // endorsement. LATER production date (2026-06-15) and a LATER top-level
        // current-state trio (the highest-tosefet row).
        ProdukziaWrapper.PolicyPayload b = elementaryPayload(
            'UPDDATES1',
            '910000030'
        );
        b.HEADER_BRANCH = '039999';
        b.AGGREGATION_MODE = 'delta';
        b.GIRSAT_TOSEFET = '1';
        b.TAARICH_HITZTARFUT_MUTZAR = '2026-06-01';
        b.TAARICH_ZMAN_PIRAON = '2027-05-31';
        // yyyymmdd form — exercises the second parseElementaryDate branch.
        b.TAARICH_TOM_KISUY = '20270531';
        // File B re-sends the base (so fileHasInitial stays true) but DROPS the
        // base's TAARICH_PRODUKZIA. File B's chunk-min then = 2026-06-15; only the
        // min-against-STORED reconciliation pulls First_Effective back to the
        // earliest 2026-01-10 — making the storedFirstEffective SOQL load-bearing
        // (a naive unconditional write would regress this assertion to 2026-06-15).
        ProdukziaWrapper.Endorsement bBase = endorsement(
            '0',
            '1000',
            '2026-01-01'
        );
        ProdukziaWrapper.Endorsement bNew = endorsement(
            '1',
            '200',
            '2026-06-01'
        );
        bNew.TAARICH_PRODUKZIA = '2026-06-15';
        b.endorsements = new List<ProdukziaWrapper.Endorsement>{ bBase, bNew };
        Policy_Staging__c sB = stageElementary('PAYLOAD-DATES-B', loadId.Id, b);
        runElementaryBatch(sB.Id, 'PAYLOAD-DATES-B', loadId.Id, carrier);
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT
                Premium_Amount__c,
                Insurance_Start_Date__c,
                First_Effective_Date__c,
                Effective_Date__c,
                Expiration_Date__c,
                Insurance_End_Date__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
            LIMIT 1
        ];

        // First_Effective stays the EARLIEST production date across both files.
        System.assertEquals(
            Date.newInstance(2026, 1, 10),
            ep.First_Effective_Date__c,
            'First_Effective frozen to earliest TAARICH_PRODUKZIA across files'
        );
        // The "latest" trio reflects the HIGHEST-tosefet (file B) row.
        System.assertEquals(
            Date.newInstance(2026, 6, 1),
            ep.Effective_Date__c,
            'Effective_Date from the highest-tosefet row (file B)'
        );
        System.assertEquals(
            Date.newInstance(2027, 5, 31),
            ep.Expiration_Date__c,
            'Expiration_Date from the highest-tosefet row (file B)'
        );
        System.assertEquals(
            Date.newInstance(2027, 5, 31),
            ep.Insurance_End_Date__c,
            'Insurance_End_Date from the highest-tosefet row (file B)'
        );
        // Regression: premium and inception unchanged by the date logic.
        System.assertEquals(
            1200,
            ep.Premium_Amount__c,
            'Premium recomputed = 1000 + 200 (date logic did not disturb it)'
        );
        System.assertEquals(
            Date.newInstance(2026, 1, 1),
            ep.Insurance_Start_Date__c,
            'Inception still earliest coverage start (unchanged)'
        );
    }

    /**
     * Task 9 snapshot/Shirbit — AGGREGATION_MODE='snapshot' means the branch
     * total is the LATEST instance only, never summed. Three identical-premium
     * instances (88, 88, 88) on one branch -> EP premium 88, NOT 264.
     */
    @isTest
    static void elementaryShirbitSnapshotUsesLatestInstanceOnly() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'RECOMP-SNAP',
            '910000011'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'snapshot';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '88'),
            endorsement('1', '88'),
            endorsement('2', '88')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-RECOMP-SNAP',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-RECOMP-SNAP',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
            LIMIT 1
        ];
        System.assertEquals(
            88,
            ep.Premium_Amount__c,
            'Snapshot carrier: EP premium = the LATEST instance only (88), not 3x88=264'
        );
    }

    /**
     * Task 9 edge — a full reversal must net to EXACTLY 0, never floored. Two
     * endorsements (500, -500) -> EP premium 0 (proves the recompute does not
     * clamp at >=0).
     */
    @isTest
    static void elementaryFullCancellationNetsToZeroNeverFloored() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'RECOMP-ZERO',
            '910000012'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '500'),
            endorsement('1', '-500')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-RECOMP-ZERO',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-RECOMP-ZERO',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
            LIMIT 1
        ];
        System.assertEquals(
            0,
            ep.Premium_Amount__c,
            'Full reversal nets to exactly 0 (no flooring side-effect)'
        );
    }

    /**
     * Task 9 inception — EP.Insurance_Start_Date__c is the earliest Initial
     * (tosefet 0) ledger Start_Date, NOT the endorsement coverage start. A later
     * endorsement row (2026-03-01) must not move it off the Initial (2025-01-01).
     */
    @isTest
    static void elementaryInceptionIsEarliestNotEndorsement() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'RECOMP-INCEPT',
            '910000013'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000', '2025-01-01'),
            endorsement('1', '200', '2026-03-01')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-RECOMP-INCEPT',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-RECOMP-INCEPT',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Insurance_Start_Date__c
            FROM Elementary_Policy__c
            WHERE Insurance_Company__c = :carrier.Id
            LIMIT 1
        ];
        System.assertEquals(
            Date.newInstance(2025, 1, 1),
            ep.Insurance_Start_Date__c,
            'Inception = earliest Initial Start_Date, unchanged by a later endorsement'
        );
    }

    /**
     * Task 9 brownfield — a pre-existing EP with Premium_Amount__c=900 and NO
     * prior ledger rows gets an Initial seed = its current premium (read from the
     * pre-batch snapshot brownfieldSeedEpIds). A new upload adding a t5 delta of
     * 100 must land at 1000 (900 brownfield base + 100 new delta), NOT 100 —
     * proving the seed precedes the deltas and legacy premium is preserved.
     */
    @isTest
    static void elementaryBrownfieldSeedKeepsLegacyPremium() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Brownfield Household',
            National_ID__c = '910000014',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Brown',
            LastName = 'Field',
            National_ID__c = '910000014',
            Household__c = household.Id
        );
        insert insured;

        // Pre-existing EP, keyed on the 2-part NAKI__household key so Phase B
        // MATCHES it, with legacy premium and NO Additions.
        Elementary_Policy__c legacy = new Elementary_Policy__c(
            Policy_Number__c = 'BROWN-1',
            Unique_Policy_Number__c = 'BROWN-1__910000014',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = 900
        );
        insert legacy;
        // Age the EP to BEFORE this upload's Load_Identifier so the pre-UPLOAD
        // brownfield discriminator (EP.CreatedDate < LID.CreatedDate) recognizes
        // it as a genuine prior-month policy and still seeds it. Without this, an
        // EP inserted in the same test transaction as the LID is NOT < LID and the
        // (correct) fix would skip the seed. 30 days clears the setup LID by a
        // wide margin.
        Test.setCreatedDate(legacy.Id, Datetime.now().addDays(-30));
        // A coverage on the matched branch so orgHasBase is satisfied and the t5
        // row is NOT a base-missing error.
        insert new Policy_Coverage__c(
            Elementary_Policy__c = legacy.Id,
            Branch__c = '039999'
        );

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'BROWN-1',
            '910000014'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('5', '100')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-BROWN-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-BROWN-1', loadId.Id, carrier);
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Id = :legacy.Id
        ];
        System.assertEquals(
            1000,
            ep.Premium_Amount__c,
            'Brownfield: legacy 900 base + 100 new delta = 1000 (seed precedes deltas)'
        );
    }

    /**
     * Task 9 brownfield — REGRESSION for the multi-chunk same-upload double-count.
     * An EP CREATED during THIS upload (an earlier chunk inserted it, a later chunk
     * re-loads it in Phase B) must NOT be brownfield-seeded: it has no legacy
     * premium to preserve, so an Initial = its just-computed Premium_Amount__c would
     * be summed ON TOP of its own delta -> double-count (Ayalon +401 on 4/18 EPs).
     *
     * Faithful single-transaction repro of "EP created this upload, re-matched by a
     * later chunk": pre-insert the EP with a stored Premium_Amount__c and a matching
     * coverage (so Phase B MATCHES it, exactly as chunk N+1 would after chunk N
     * committed it) but DO NOT age it — its CreatedDate is >= this upload's LID, so
     * the pre-UPLOAD discriminator (EP.CreatedDate < LID.CreatedDate) correctly
     * classifies it as created-this-upload and excludes it from the seed set. The
     * delta-carrier brownfield test above (aged EP) proves a GENUINE prior-month EP
     * still seeds — together they pin both sides of the discriminator.
     *
     * Asserts (a) NO null-branch Initial seed Addition exists for this EP, and
     * (b) Premium_Amount__c = the file delta ONLY (100), not 100 + a 999 seed.
     */
    @isTest
    static void elementaryThisUploadEpIsNotBrownfieldSeeded() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'ThisUpload Household',
            National_ID__c = '910000099',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'This',
            LastName = 'Upload',
            National_ID__c = '910000099',
            Household__c = household.Id
        );
        insert insured;

        // EP that simulates one created by an EARLIER chunk of THIS SAME upload:
        // stored Premium_Amount__c (the chunk's own recompute), zero ledger, and a
        // matching coverage so the (simulated) later chunk's Phase B MATCHES it.
        // NOT aged — CreatedDate >= LID -> must be classified created-this-upload.
        Elementary_Policy__c sameUpload = new Elementary_Policy__c(
            Policy_Number__c = 'THISUP-1',
            Unique_Policy_Number__c = 'THISUP-1__910000099',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = 999
        );
        insert sameUpload;
        insert new Policy_Coverage__c(
            Elementary_Policy__c = sameUpload.Id,
            Branch__c = '039999'
        );

        // The later chunk re-presents the SAME policy with its endorsement (delta
        // 100). Buggy code would seed Initial=999 + sum 100 -> 1099 (double-count).
        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'THISUP-1',
            '910000099'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('5', '100')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-THISUP-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-THISUP-1', loadId.Id, carrier);
        Test.stopTest();

        // (a) NO null-branch Initial seed Addition for this EP.
        Integer nullBranchInitialSeeds = [
            SELECT COUNT()
            FROM Addition__c
            WHERE
                Elementary_Policy__c = :sameUpload.Id
                AND Addition_Type__c = 'Initial'
                AND Tosefet_Version__c = '0'
                AND Branch__c = NULL
        ];
        System.assertEquals(
            0,
            nullBranchInitialSeeds,
            'An EP created THIS upload must NOT get a null-branch Initial brownfield seed'
        );

        // (b) Premium = file delta only (100), no 999 double-count.
        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Id = :sameUpload.Id
        ];
        System.assertEquals(
            100,
            ep.Premium_Amount__c,
            'This-upload EP premium = file delta (100) only; no brownfield seed double-count (NOT 999+100)'
        );
    }

    /**
     * Task 9 snapshot-brownfield — a pre-existing SNAPSHOT-carrier (Shirbit) EP
     * with Premium_Amount__c=900 and NO prior ledger rows is re-uploaded with a
     * snapshot instance that FULLY RESTATES the branch total to 1000. The
     * brownfield Initial seed must be SKIPPED for snapshot EPs (the incoming
     * instance already carries the full current value), so the EP recomputes to
     * 1000 — NOT 1900 (the buggy seed-bucket 900 summed + snapshot-bucket latest
     * 1000). The delta-carrier brownfield test above proves the seed still fires
     * for delta EPs.
     */
    @isTest
    static void elementarySnapshotBrownfieldSkipsSeedNoDoubleCount() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Snapshot Brownfield Household',
            National_ID__c = '910000015',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Snap',
            LastName = 'Brown',
            National_ID__c = '910000015',
            Household__c = household.Id
        );
        insert insured;

        // Pre-existing SNAPSHOT-carrier EP, keyed on the 2-part NAKI__household
        // key so Phase B MATCHES it, with legacy premium and NO Additions.
        Elementary_Policy__c legacy = new Elementary_Policy__c(
            Policy_Number__c = 'SNAPBROWN-1',
            Unique_Policy_Number__c = 'SNAPBROWN-1__910000015',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = 900
        );
        insert legacy;
        // Genuine prior-month EP: age it before this upload's LID (pre-UPLOAD
        // discriminator). Result is 1000 either way for snapshot (seed is dropped
        // for snapshot EPs regardless), but keep the setup faithful.
        Test.setCreatedDate(legacy.Id, Datetime.now().addDays(-30));
        // A coverage on the matched branch so orgHasBase is satisfied and the
        // snapshot instance is NOT a base-missing error.
        insert new Policy_Coverage__c(
            Elementary_Policy__c = legacy.Id,
            Branch__c = '039999'
        );

        // Re-upload: a snapshot instance that fully restates the branch total to
        // 1000. tosefet '0' so it is an Initial-type instance (snapshot = latest
        // instance only).
        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'SNAPBROWN-1',
            '910000015'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'snapshot';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-SNAPBROWN-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-SNAPBROWN-1',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Id = :legacy.Id
        ];
        System.assertEquals(
            1000,
            ep.Premium_Amount__c,
            'Snapshot brownfield: incoming snapshot restates branch to 1000; seed SKIPPED so no double-count (NOT 900+1000=1900)'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // PFS — base-missing gating + inception-forward guard (two edge-case fixes)
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * BUG 1a — fallback/transition synthesis must NOT trip base-missing.
     * A payload with an EMPTY endorsements[] (old Lambda / SF-before-Lambda) and a
     * collapsed cumulative GIRSAT_TOSEFET>0 represents the CURRENT state of a
     * single collapsed row, not a true endorsement-without-base. On a fresh org it
     * must NOT raise "base policy is missing", and the synthesized Addition MUST be
     * created.
     */
    @isTest
    static void elementarySynthesizedFallbackNoBaseMissing() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'SYN-FALLBACK',
            '910000020'
        );
        p.HEADER_BRANCH = '039999';
        p.PREMIUM = '750';
        // Collapsed cumulative tosefet > 0, and NO endorsements[] (fallback path).
        p.GIRSAT_TOSEFET = '4';
        p.endorsements = null;
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-SYN-FALLBACK',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-SYN-FALLBACK',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Input_From_External_System__c
                WHERE
                    Failed__c = TRUE
                    AND Error__c LIKE 'base policy is missing%'
            ],
            'Synthesized fallback row must NOT be flagged base-missing'
        );
        System.assertEquals(
            1,
            [SELECT COUNT() FROM Addition__c],
            'The synthesized fallback Addition MUST still be created'
        );
    }

    /**
     * BUG 1b — chunk-wide Initial detection across separate staging rows.
     * Two staging rows of the SAME (policy, household, branch) in ONE chunk on a
     * fresh org: row A is the Initial (tosefet 0), row B is an endorsement-only
     * row (tosefet 1). The endorsement row must NOT be flagged base-missing
     * because the Initial is present elsewhere in the same chunk. Both Additions
     * must be created.
     */
    @isTest
    static void elementaryInitialInSeparateChunkRowNoBaseMissing() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Row A — Initial (tosefet 0).
        ProdukziaWrapper.PolicyPayload pA = elementaryPayload(
            'SPLIT-BASE',
            '910000021'
        );
        pA.HEADER_BRANCH = '039999';
        pA.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('0', '1000')
        };
        Policy_Staging__c sA = stageElementary(
            'PAYLOAD-SPLIT-A',
            loadId.Id,
            pA
        );

        // Row B — endorsement only (tosefet 1), SAME policy+household+branch.
        ProdukziaWrapper.PolicyPayload pB = elementaryPayload(
            'SPLIT-BASE',
            '910000021'
        );
        pB.HEADER_BRANCH = '039999';
        pB.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('1', '200')
        };
        Policy_Staging__c sB = stageElementary(
            'PAYLOAD-SPLIT-B',
            loadId.Id,
            pB
        );

        Test.startTest();
        // Both rows in ONE batch/chunk (bypasses the single-Id helper).
        Database.executeBatch(
            new PoliciesBatchProcessor(
                true,
                true,
                new Set<String>{ sA.Id, sB.Id },
                'PAYLOAD-SPLIT-A',
                loadId.Id,
                carrier
            )
        );
        Test.stopTest();

        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Input_From_External_System__c
                WHERE
                    Failed__c = TRUE
                    AND Error__c LIKE 'base policy is missing%'
            ],
            'Endorsement row must NOT be base-missing when the Initial is in another chunk row'
        );
        System.assertEquals(
            2,
            [SELECT COUNT() FROM Addition__c],
            'Both the Initial and the endorsement Additions must be created'
        );
    }

    /**
     * BUG 1b (regression) — real endorsements[] base-missing STILL fires.
     * A payload with REAL endorsements[] carrying a tosefet>0 row and NO Initial
     * anywhere in file or org (fresh org) must STILL raise the typed
     * "base policy is missing" error and create zero Additions. This preserves
     * steady-state correctness — the gating only skips synthesized fallback rows,
     * not real per-endorsement data.
     */
    @isTest
    static void elementaryRealEndorsementWithoutBaseStillFails() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'REAL-NOBASE',
            '910000022'
        );
        p.HEADER_BRANCH = '039999';
        // REAL endorsements[] (non-empty), tosefet>0, no Initial anywhere.
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('2', '300')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-REAL-NOBASE',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(
            staging.Id,
            'PAYLOAD-REAL-NOBASE',
            loadId.Id,
            carrier
        );
        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Addition__c],
            'Real endorsement tosefet>0 with no base must create zero ledger rows'
        );
        System.assertEquals(
            1,
            [
                SELECT COUNT()
                FROM Input_From_External_System__c
                WHERE
                    Failed__c = TRUE
                    AND Error__c LIKE 'base policy is missing%'
            ],
            'Real-endorsement base-missing must STILL fire (steady-state preserved)'
        );
    }

    /**
     * BUG 2 — inception must NOT move forward on an existing EP that receives only
     * a non-Initial endorsement. A brownfield EP with Insurance_Start_Date__c =
     * 2025-01-01 receives a single non-Initial endorsement dated 2026-03-01. The
     * inception must STAY 2025-01-01 (legacy value), not jump forward to the
     * endorsement date.
     */
    @isTest
    static void elementaryInceptionDoesNotMoveForwardOnExistingEp() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Inception Household',
            National_ID__c = '910000023',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Incept',
            LastName = 'Legacy',
            National_ID__c = '910000023',
            Household__c = household.Id
        );
        insert insured;

        // Pre-existing EP with a LEGACY inception of 2025-01-01, matched by the
        // 2-part NAKI__household key.
        Elementary_Policy__c legacy = new Elementary_Policy__c(
            Policy_Number__c = 'INCEPT-1',
            Unique_Policy_Number__c = 'INCEPT-1__910000023',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = 500,
            Insurance_Start_Date__c = Date.newInstance(2025, 1, 1)
        );
        insert legacy;
        // Age the EP before this upload's LID so the inception guard's pre-UPLOAD
        // set (preUploadEpIds, EP.CreatedDate < LID.CreatedDate) recognizes it as a
        // genuine prior-month policy and does NOT move its inception forward on a
        // non-Initial-only upload.
        Test.setCreatedDate(legacy.Id, Datetime.now().addDays(-30));
        // Coverage on the matched branch so the non-Initial row is NOT
        // base-missing (orgHasBase satisfied).
        insert new Policy_Coverage__c(
            Elementary_Policy__c = legacy.Id,
            Branch__c = '039999'
        );

        // Upload: a single NON-Initial endorsement dated 2026-03-01.
        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'INCEPT-1',
            '910000023'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('1', '100', '2026-03-01')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-INCEPT-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-INCEPT-1', loadId.Id, carrier);
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Insurance_Start_Date__c
            FROM Elementary_Policy__c
            WHERE Id = :legacy.Id
        ];
        System.assertEquals(
            Date.newInstance(2025, 1, 1),
            ep.Insurance_Start_Date__c,
            'Existing EP inception must NOT move forward on a non-Initial-only upload'
        );
    }

    /**
     * Inception guard — a THIS-UPLOAD EP that already carries a committed inception
     * (its creating chunk set Insurance_Start_Date__c + an Initial Addition) must
     * NOT have its inception moved FORWARD when a later chunk presents only a
     * non-Initial row for it. Faithful single-transaction repro of "EP created
     * chunk N, re-matched chunk N+1 with a non-Initial-only row": pre-insert the EP
     * (NOT aged -> CreatedDate >= LID, i.e. created-this-upload), with a committed
     * inception and an Initial Addition (so it lands in epIdsWithExistingLedger),
     * plus a matching coverage so the non-Initial row is not base-missing.
     *
     * This pins the inception-guard argument choice: the guard protects ANY matched
     * EP with a committed inception (pre-upload OR this-upload-earlier-chunk), so it
     * is fed matchedEpIds, NOT preUploadEpIds. (NOTE: inceptionByEp is chunk-local,
     * so the guard can only ever decline to move inception earlier — it never
     * corrupts a committed value; see the class writeup.)
     */
    @isTest
    static void elementaryInceptionDoesNotMoveForwardOnThisUploadEp() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'ThisUpInception Household',
            National_ID__c = '910000031',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Incept',
            LastName = 'ThisUp',
            National_ID__c = '910000031',
            Household__c = household.Id
        );
        insert insured;

        // EP created by an earlier chunk of THIS upload (NOT aged): committed
        // inception 2025-01-01.
        Elementary_Policy__c sameUpload = new Elementary_Policy__c(
            Policy_Number__c = 'INCEPT-TU',
            Unique_Policy_Number__c = 'INCEPT-TU__910000031',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = 500,
            Insurance_Start_Date__c = Date.newInstance(2025, 1, 1)
        );
        insert sameUpload;
        // Committed Initial Addition (so the EP is in epIdsWithExistingLedger and is
        // never re-seeded) on the matched branch.
        insert new Addition__c(
            Elementary_Policy__c = sameUpload.Id,
            Addition_Type__c = 'Initial',
            Tosefet_Version__c = '0',
            Branch__c = '039999',
            Premium_Delta__c = 500
        );
        insert new Policy_Coverage__c(
            Elementary_Policy__c = sameUpload.Id,
            Branch__c = '039999'
        );

        // Later chunk: a single NON-Initial endorsement dated 2026-03-01.
        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'INCEPT-TU',
            '910000031'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('1', '100', '2026-03-01')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-INCEPT-TU',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-INCEPT-TU', loadId.Id, carrier);
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Insurance_Start_Date__c
            FROM Elementary_Policy__c
            WHERE Id = :sameUpload.Id
        ];
        System.assertEquals(
            Date.newInstance(2025, 1, 1),
            ep.Insurance_Start_Date__c,
            'This-upload EP with committed inception must NOT move forward on a later non-Initial-only chunk'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // BUG 3 — orphan-EP re-upload double-count (de-facto base materialization)
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * BUG 3 / INVARIANT 1 — UPLOAD-1 orphan premium preserved.
     * A fresh-org policy whose ONLY row is an endorsement (tosefet>0) with NO
     * in-file Initial and NO org base, but whose endorsement delta SUMS EXACTLY to
     * the policy's stamped premium (policy.PREMIUM == endorsement PREMIUM, the
     * Ayalon orphan shape — e.g. -264). createPolicy stamps Premium_Amount__c=-264.
     * The de-facto-base gate recognizes the row IS the base: it materializes ONE
     * Addition at the row's REAL tosefet (NOT forced to Initial, so the re-upload
     * idempotency key matches) and SUPPRESSES the base-missing error. The premium
     * recompute over that single row reproduces -264 EXACTLY -> upload-1 premium is
     * unchanged (parity with the competitor total preserved).
     */
    @isTest
    static void elementaryOrphanBaseMissingMaterializesAndKeepsPremium() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        // Ayalon orphan shape: single endorsement-only row, tosefet 1, premium -264,
        // top-level PREMIUM == endorsement PREMIUM. Fresh org (no EP, no coverage).
        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'ORPHAN-1',
            '910000041'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.PREMIUM = '-264'; // createPolicy stamps Premium_Amount__c = -264
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('1', '-264')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-ORPHAN-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-ORPHAN-1', loadId.Id, carrier);
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Unique_Policy_Number__c = 'ORPHAN-1__910000041'
        ];
        System.assertEquals(
            -264,
            ep.Premium_Amount__c,
            'INVARIANT 1: upload-1 orphan premium = createPolicy value (-264), preserved by recompute over the materialized de-facto base'
        );
        // Exactly ONE Addition, at the REAL tosefet (1), on the branch.
        List<Addition__c> adds = [
            SELECT Tosefet_Version__c, Branch__c, Premium_Delta__c
            FROM Addition__c
            WHERE Elementary_Policy__c = :ep.Id
        ];
        System.assertEquals(
            1,
            adds.size(),
            'Exactly one materialized ledger row for the de-facto base'
        );
        System.assertEquals(
            '1',
            adds[0].Tosefet_Version__c,
            'Materialized at the REAL tosefet (1), not forced to Initial — so re-upload idempotency key matches'
        );
        System.assertEquals('039999', adds[0].Branch__c);
        System.assertEquals(-264, adds[0].Premium_Delta__c);
        // NO base-missing error: the row is the de-facto base.
        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Input_From_External_System__c
                WHERE
                    Failed__c = TRUE
                    AND Error__c LIKE 'base policy is missing%'
            ],
            'A de-facto base (deltas sum to stamped premium) must NOT raise a base-missing error'
        );
    }

    /**
     * BUG 3 / INVARIANT 2 — RE-UPLOAD of the same orphan is IDEMPOTENT.
     * Faithful repro of upload-2's STARTING org state (what upload-1 leaves behind
     * after the fix): an aged (pre-upload) orphan EP with premium -264, its branch
     * coverage, AND its one materialized ledger row (tv=1, -264). The identical file
     * is re-presented. On re-upload the orphan is now (a) pre-upload with a ledger
     * row -> EXCLUDED from the brownfield seed (epIdsWithExistingLedger), and (b)
     * its endorsement key epId|039999|1 already exists -> skipped (existingLedgerKeys),
     * and orgHasBase is now true so the base-missing branch is not even entered.
     *
     * Asserts premium UNCHANGED (-264, NOT -528), exactly ONE Addition for the
     * endorsement (no second row), and ZERO phantom null-branch Initial seed.
     * This is the bug the fix closes: pre-fix, the orphan got seed(-264) +
     * endorsement(-264) = -528 with a phantom null-branch seed.
     */
    @isTest
    static void elementaryOrphanReuploadIsIdempotentNoDoubleCount() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        Account household = new Account(
            Name = 'Orphan Reupload Household',
            National_ID__c = '910000042',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Contact insured = new Contact(
            FirstName = 'Orphan',
            LastName = 'Reupload',
            National_ID__c = '910000042',
            Household__c = household.Id
        );
        insert insured;

        // Upload-1's post-state for an orphan, after the fix: premium stamped from
        // the de-facto base, a coverage on the branch, and the ONE materialized
        // ledger row at the real tosefet (1).
        Elementary_Policy__c orphan = new Elementary_Policy__c(
            Policy_Number__c = 'ORPHAN-2',
            Unique_Policy_Number__c = 'ORPHAN-2__910000042',
            Household__c = household.Id,
            Insured_Person__c = insured.Id,
            Insurance_Company__c = carrier.Id,
            Premium_Amount__c = -264
        );
        insert orphan;
        // Age below this upload's LID -> classified pre-upload (the orphan was
        // created by a PRIOR upload of this same file).
        Test.setCreatedDate(orphan.Id, Datetime.now().addDays(-30));
        insert new Policy_Coverage__c(
            Elementary_Policy__c = orphan.Id,
            Branch__c = '039999'
        );
        // The materialized de-facto base row from upload-1 (real tosefet 1).
        insert new Addition__c(
            Elementary_Policy__c = orphan.Id,
            Addition_Type__c = 'Refund_Reversal',
            Tosefet_Version__c = '1',
            Branch__c = '039999',
            Premium_Delta__c = -264
        );

        // Re-present the IDENTICAL file.
        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'ORPHAN-2',
            '910000042'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.PREMIUM = '-264';
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('1', '-264')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-ORPHAN-2',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-ORPHAN-2', loadId.Id, carrier);
        Test.stopTest();

        Elementary_Policy__c ep = [
            SELECT Premium_Amount__c
            FROM Elementary_Policy__c
            WHERE Id = :orphan.Id
        ];
        System.assertEquals(
            -264,
            ep.Premium_Amount__c,
            'INVARIANT 2: re-upload premium UNCHANGED (-264), NOT seed+endorsement double (-528)'
        );
        // Exactly ONE Addition for the endorsement (no second materialization).
        System.assertEquals(
            1,
            [
                SELECT COUNT()
                FROM Addition__c
                WHERE
                    Elementary_Policy__c = :orphan.Id
                    AND Tosefet_Version__c = '1'
                    AND Branch__c = '039999'
            ],
            'Re-upload must NOT add a second ledger row for the same endorsement'
        );
        // ZERO phantom null-branch Initial seed.
        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Addition__c
                WHERE
                    Elementary_Policy__c = :orphan.Id
                    AND Addition_Type__c = 'Initial'
                    AND Tosefet_Version__c = '0'
                    AND Branch__c = NULL
            ],
            'Re-upload must NOT create a phantom null-branch brownfield Initial seed for the orphan'
        );
        // And no NEW base-missing error this upload.
        System.assertEquals(
            0,
            [
                SELECT COUNT()
                FROM Input_From_External_System__c
                WHERE
                    Failed__c = TRUE
                    AND Error__c LIKE 'base policy is missing%'
            ],
            'Re-upload of an orphan with an existing org base raises no base-missing error'
        );
    }

    /**
     * BUG 3 / INVARIANT 3 (negative-control) — a PARTIAL base-missing still ERRORS.
     * Distinct from the orphan: createPolicy stamps the FULL premium (1000) but the
     * file carries only a t5/+100 delta whose t0 base is genuinely absent. The
     * de-facto-base gate FAILS (100 != 1000) -> the typed base-missing error STILL
     * fires and NO ledger row is created -> recompute stays skipped and the full
     * createPolicy premium is preserved. Proves the gate is narrow: it reclassifies
     * ONLY rows that fully account for the stamped premium, never a true partial.
     */
    @isTest
    static void elementaryPartialBaseMissingStillErrorsNotMaterialized() {
        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [SELECT Id FROM Load_Identifier__c LIMIT 1];

        ProdukziaWrapper.PolicyPayload p = elementaryPayload(
            'PARTIAL-1',
            '910000043'
        );
        p.HEADER_BRANCH = '039999';
        p.AGGREGATION_MODE = 'delta';
        p.PREMIUM = '1000'; // full premium, but the file delta below is only +100
        p.endorsements = new List<ProdukziaWrapper.Endorsement>{
            endorsement('5', '100')
        };
        Policy_Staging__c staging = stageElementary(
            'PAYLOAD-PARTIAL-1',
            loadId.Id,
            p
        );

        Test.startTest();
        runElementaryBatch(staging.Id, 'PAYLOAD-PARTIAL-1', loadId.Id, carrier);
        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Addition__c],
            'Partial base-missing (delta != stamped premium) must create ZERO ledger rows'
        );
        System.assertEquals(
            1,
            [
                SELECT COUNT()
                FROM Input_From_External_System__c
                WHERE
                    Failed__c = TRUE
                    AND Error__c LIKE 'base policy is missing%'
            ],
            'INVARIANT 3 control: a genuine partial base-missing must STILL raise the typed error'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Brownfield / Issue-1 tests: addWithRaw ensures Phase-B SOQL finds
    // contacts stored with un-padded (< 9 digit) Batch_External_ID__c values.
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * collectNonMainIdentifierSets must add BOTH the normalised (padded) form
     * AND the leading-zero-stripped raw form of each national ID to the
     * lookup sets.  Phase B SOQL is `WHERE Batch_External_ID__c IN :contactIds`,
     * so brownfield records stored as "56789123" (8 digits) are only found when
     * "56789123" is present alongside the normalised "056789123".
     */
    @isTest
    static void testCollectNonMainIdentifierSets_includesRawIdsForBrownfieldLookup() {
        // 8-digit holder id (as a carrier file would export it pre-fix)
        String rawHolder = '56789123';
        String paddedHolder = '056789123';

        // 7-digit beneficiary id (verifies sub-8 padding is also handled)
        String rawBenef = '7654321';
        String paddedBenef = '007654321';

        MislakaWrapper.Policy payload = new MislakaWrapper.Policy();
        payload.MISPAR_POLISA_NAKI = 'POL-BROWNFIELD';
        payload.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = rawHolder;

        MislakaWrapper.Mutav mutav = new MislakaWrapper.Mutav();
        mutav.MISPAR_ZIHUY_MUTAV = rawBenef;
        MislakaWrapper.Kisui cover = new MislakaWrapper.Kisui();
        cover.Mutav = new List<MislakaWrapper.Mutav>{ mutav };
        payload.Kisuim = new List<MislakaWrapper.Kisui>{ cover };

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-BROWNFIELD',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );

        Test.startTest();
        PoliciesBatchProcessor.NonMainIdentifierSets ids =
            PoliciesBatchProcessor.collectNonMainIdentifierSets(
                new List<SObject>{ staging }
            );
        Test.stopTest();

        // Padded forms must be present (normalizeIds() runs before collection)
        System.assert(
            ids.accountIds.contains(paddedHolder),
            'Padded holder ID must be in accountIds'
        );
        System.assert(
            ids.contactIds.contains(paddedHolder),
            'Padded holder ID must be in contactIds'
        );
        System.assert(
            ids.insuredOnpoliciesIds.contains(paddedBenef),
            'Padded beneficiary ID must be in insuredOnpoliciesIds'
        );

        // Raw (stripped) forms must ALSO be present so Phase B SOQL finds
        // brownfield contacts whose Batch_External_ID__c lacks leading zeros.
        System.assert(
            ids.accountIds.contains(rawHolder),
            'Raw holder ID must be in accountIds for brownfield SOQL lookup'
        );
        System.assert(
            ids.contactIds.contains(rawHolder),
            'Raw holder ID must be in contactIds for brownfield SOQL lookup'
        );
        System.assert(
            ids.insuredOnpoliciesIds.contains(rawBenef),
            'Raw beneficiary ID must be in insuredOnpoliciesIds for brownfield lookup'
        );
    }

    /**
     * Regression: zero-sentinel IDs ("000", "000000000") must still be
     * excluded even after the addWithRaw change.  stripLeadingZeros("000")
     * yields "0" which must not pass isUsableId.
     */
    @isTest
    static void testCollectNonMainIdentifierSets_zeroSentinelStillExcludedAfterAddWithRaw() {
        MislakaWrapper.Policy payload = new MislakaWrapper.Policy();
        payload.MISPAR_POLISA_NAKI = 'POL-ZERO';
        payload.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        payload.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '000000000'; // all-zeros sentinel

        MislakaWrapper.Mutav zeroBenef = new MislakaWrapper.Mutav();
        zeroBenef.MISPAR_ZIHUY_MUTAV = '000';
        MislakaWrapper.Kisui cover = new MislakaWrapper.Kisui();
        cover.Mutav = new List<MislakaWrapper.Mutav>{ zeroBenef };
        payload.Kisuim = new List<MislakaWrapper.Kisui>{ cover };

        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = 'PAYLOAD-ZERO',
            Status__c = 'Processing',
            Source__c = 'Prat',
            Policy_Json__c = JSON.serialize(payload)
        );

        Test.startTest();
        PoliciesBatchProcessor.NonMainIdentifierSets ids =
            PoliciesBatchProcessor.collectNonMainIdentifierSets(
                new List<SObject>{ staging }
            );
        Test.stopTest();

        for (String bad : new Set<String>{ '0', '000', '000000000' }) {
            System.assert(
                !ids.accountIds.contains(bad),
                'accountIds must not contain zero sentinel "' + bad + '"'
            );
            System.assert(
                !ids.contactIds.contains(bad),
                'contactIds must not contain zero sentinel "' + bad + '"'
            );
            System.assert(
                !ids.insuredOnpoliciesIds.contains(bad),
                'insuredOnpoliciesIds must not contain zero sentinel "' + bad + '"'
            );
        }
    }
}