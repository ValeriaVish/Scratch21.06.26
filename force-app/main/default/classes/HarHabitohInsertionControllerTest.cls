@isTest
public class HarHabitohInsertionControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();

        // Seed an Insurance_Companies-RT Account named "Test Carrier" so the
        // carrier-lookup (ProdukziaWrapper.getCarrierId) resolves cleanly for
        // tests that don't explicitly model an unresolved-carrier scenario.
        // Without this, every test that sets policy.COMPANY = 'Test Carrier'
        // would trip the carrier-miss path and flip the load to
        // "Completed with errors".
        //
        // The Account insert runs inside System.runAs to detach it from the
        // PermissionSetAssignment DML above; mixing setup-object DML
        // (User/PermissionSetAssignment) with non-setup-object DML (Account)
        // in the same transaction triggers MIXED_DML_OPERATION.
        Id carrierRTId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new Account(
                Name = 'Test Carrier',
                Vat_Number__c = 'TC-' + System.currentTimeMillis(),
                Carrier_Email__c = 'test-carrier@example.com',
                Mobile_Phone__c = '0500000000',
                RecordTypeId = carrierRTId
            );
        }
    }

    @isTest
    static void testExecuteForContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create test data for Contact
                Account carrier = new Account(Name = 'Test Carrier');
                insert carrier;

                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact',
                    AccountId = carrier.Id
                );
                insert testContact;

                ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;

                HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
                policy.POLICY_NUMBER = '12345';
                policy.COMPANY = 'Test Carrier';
                policy.TAG = 'HEALTH';
                policy.PRODUCT_TYPE = 'Health Insurance';
                policy.MAIN_BRANCH = 'Main Branch';
                policy.ACTIVE = '1';
                policy.Covers = new List<HarHabituchWrapper.Covers>();

                HarHabituchWrapper.Covers cover1 = new HarHabituchWrapper.Covers();
                cover1.PLAN_CLASTIFIED = '1';
                cover1.END_DATE = '2025-12-31';
                cover1.START_DATE = '2025-01-01';
                cover1.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover1.SECONDARY_BRANCH = 'Cover 1';
                policy.Covers.add(cover1);

                HarHabituchWrapper.PolicyPayload elemPolicy = new HarHabituchWrapper.PolicyPayload();
                elemPolicy.POLICY_NUMBER = '123566';
                elemPolicy.COMPANY = 'Test Carrier';
                elemPolicy.TAG = 'ELEMENTARY';
                elemPolicy.PRODUCT_TYPE = 'Car Insurance';
                elemPolicy.MAIN_BRANCH = 'Main Branch';
                elemPolicy.ACTIVE = '1';
                elemPolicy.Covers = new List<HarHabituchWrapper.Covers>();

                HarHabituchWrapper.Covers cover2 = new HarHabituchWrapper.Covers();
                cover2.PLAN_CLASTIFIED = '2';
                cover2.END_DATE = '2025-12-31';
                cover2.START_DATE = '2025-01-01';
                cover2.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover2.SECONDARY_BRANCH = 'Cover 1';
                elemPolicy.Covers.add(cover2);

                List<HarHabituchWrapper.PolicyPayload> policies = new List<HarHabituchWrapper.PolicyPayload>{
                    policy,
                    elemPolicy
                };

                Test.startTest();
                HarHabitohInsertionController controller = new HarHabitohInsertionController(
                    loadIdentifier,
                    testContact.Id,
                    policies
                );
                controller.execute(null);
                Test.stopTest();

                // Verify insertions
                List<Input_From_External_System__c> inputList = [
                    SELECT Id, Policy_Number__c
                    FROM Input_From_External_System__c
                    WHERE Insured_Person__c = :testContact.Id
                ];
                System.assertEquals(
                    2,
                    inputList.size(),
                    'Expected 2 input record to be inserted'
                );

                // Verify if Life_Policy was inserted
                List<Life_Policy__c> lifePolicies = [
                    SELECT Id, Policy_Number__c
                    FROM Life_Policy__c
                    WHERE Insured_Person__c = :testContact.Id
                ];
                System.assertEquals(
                    1,
                    lifePolicies.size(),
                    'Expected 1 Life Policy record to be inserted'
                );

                // Verify if covers were inserted
                List<Policy_Coverage__c> coverages = [
                    SELECT Id, Actual_Insurance_Payment_Cur__c
                    FROM Policy_Coverage__c
                    WHERE Contact__c = :testContact.Id
                ];
                System.assertEquals(
                    2,
                    coverages.size(),
                    'Expected 1 coverage record to be inserted'
                );
            }
        }
    }

    @isTest
    static void testExecuteForFinanceConsult() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create test data for Finance Consultation
                Account carrier = new Account(Name = 'Test Carrier');
                insert carrier;

                Finance_Consult__c testFinance = new Finance_Consult__c(
                    Name = 'Test Finance Consult'
                );
                insert testFinance;

                Load_Identifier__c loadIdentifier = new Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;

                HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
                policy.POLICY_NUMBER = '12345';
                policy.COMPANY = 'Test Carrier';
                policy.TAG = 'HEALTH';
                policy.PRODUCT_TYPE = 'Health Insurance';
                policy.MAIN_BRANCH = 'Main Branch';
                policy.ACTIVE = 'Active';
                policy.Covers = new List<HarHabituchWrapper.Covers>();

                HarHabituchWrapper.Covers cover1 = new HarHabituchWrapper.Covers();
                cover1.PLAN_CLASTIFIED = '2';
                cover1.END_DATE = '2025-12-31';
                cover1.START_DATE = '2025-01-01';
                cover1.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover1.SECONDARY_BRANCH = 'Cover 1';
                policy.Covers.add(cover1);

                HarHabituchWrapper.PolicyPayload elemPolicy = new HarHabituchWrapper.PolicyPayload();
                elemPolicy.POLICY_NUMBER = '5666';
                elemPolicy.COMPANY = 'Test Carrier';
                elemPolicy.TAG = 'ELEMENTARY';
                elemPolicy.PRODUCT_TYPE = 'Car Insurance';
                elemPolicy.MAIN_BRANCH = 'Main Branch';
                elemPolicy.ACTIVE = '1';
                elemPolicy.Covers = new List<HarHabituchWrapper.Covers>();

                HarHabituchWrapper.Covers cover2 = new HarHabituchWrapper.Covers();
                cover2.PLAN_CLASTIFIED = '2';
                cover2.END_DATE = '2025-12-31';
                cover2.START_DATE = '2025-01-01';
                cover2.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover2.SECONDARY_BRANCH = 'Cover 1';
                elemPolicy.Covers.add(cover2);

                List<HarHabituchWrapper.PolicyPayload> policies = new List<HarHabituchWrapper.PolicyPayload>{
                    policy,
                    elemPolicy
                };

                Test.startTest();
                HarHabitohInsertionController controller = new HarHabitohInsertionController(
                    loadIdentifier,
                    testFinance.Id,
                    policies
                );
                controller.execute(null);
                Test.stopTest();

                // Verify insertions for Finance Consultation
                List<Input_From_External_System__c> inputList = [
                    SELECT Id, Policy_Number__c
                    FROM Input_From_External_System__c
                    WHERE Potential__c = :testFinance.Id
                ];
                System.assertEquals(
                    2,
                    inputList.size(),
                    'Expected 1 input record to be inserted for Finance Consult'
                );

                // Verify if Life_Policy was inserted for Finance Consult
                List<Life_Policy__c> lifePolicies = [
                    SELECT Id, Policy_Number__c
                    FROM Life_Policy__c
                    WHERE Potential__c = :testFinance.Id
                ];
                System.assertEquals(
                    1,
                    lifePolicies.size(),
                    'Expected 1 Life Policy record to be inserted for Finance Consult'
                );

                // Verify if covers were inserted for Finance Consult
                List<Policy_Coverage__c> coverages = [
                    SELECT Id, Actual_Insurance_Payment_Cur__c
                    FROM Policy_Coverage__c
                    WHERE Potential__c = :testFinance.Id
                ];
                System.assertEquals(
                    2,
                    coverages.size(),
                    'Expected 1 coverage record to be inserted for Finance Consult'
                );
            }
        }
    }

    /**
     * PFS-400 regression: when a policy number already exists in the org for a
     * different Contact, the new run must NOT overwrite that record. It should
     * skip the row, log the collision to Event_File_Content__c, and mark the
     * load as Failed (since 1-of-1 row failed).
     */
    @isTest
    static void shouldSkipRowAndLogWhenSamePolicyNumberExistsForDifferentContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        System.runAs(user) {
            Account carrier = new Account(Name = 'Test Carrier');
            insert carrier;

            Contact contactA = new Contact(
                FirstName = 'Owner',
                LastName = 'A',
                AccountId = carrier.Id
            );
            Contact contactB = new Contact(
                FirstName = 'Inbound',
                LastName = 'B',
                AccountId = carrier.Id
            );
            insert new List<Contact>{ contactA, contactB };

            // Pre-existing Life_Policy under Contact A — must remain untouched.
            Life_Policy__c existingForA = new Life_Policy__c(
                Name = 'Health-Main-221101',
                Policy_Number__c = '221101',
                Insured_Person__c = contactA.Id,
                Data_Validity_Date__c = Date.today().addDays(-30)
            );
            insert existingForA;

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                Name = 'Collision Load'
            );
            insert loadIdentifier;

            HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
            policy.POLICY_NUMBER = '221101';
            policy.COMPANY = 'Test Carrier';
            policy.TAG = 'HEALTH';
            policy.PRODUCT_TYPE = 'Health Insurance';
            policy.MAIN_BRANCH = 'Main Branch';
            policy.ACTIVE = '1';
            policy.Covers = new List<HarHabituchWrapper.Covers>();

            List<HarHabituchWrapper.PolicyPayload> policies = new List<HarHabituchWrapper.PolicyPayload>{
                policy
            };

            Test.startTest();
            HarHabitohInsertionController controller = new HarHabitohInsertionController(
                loadIdentifier,
                contactB.Id,
                policies
            );
            controller.execute(null);
            Test.stopTest();

            // Contact A's pre-existing record must be unchanged.
            Life_Policy__c reloadA = [
                SELECT Id, Insured_Person__c, Data_Validity_Date__c
                FROM Life_Policy__c
                WHERE Id = :existingForA.Id
            ];
            System.assertEquals(
                contactA.Id,
                reloadA.Insured_Person__c,
                'Contact A pre-existing policy must remain owned by A'
            );
            System.assertEquals(
                Date.today().addDays(-30),
                reloadA.Data_Validity_Date__c,
                'Contact A Data_Validity_Date must remain untouched'
            );

            // Contact B must NOT have a new Life_Policy for 221101 (skipped, not duplicated).
            List<Life_Policy__c> bPolicies = [
                SELECT Id
                FROM Life_Policy__c
                WHERE Insured_Person__c = :contactB.Id
            ];
            System.assertEquals(
                0,
                bPolicies.size(),
                'Contact B must not have a duplicate policy on collision-skip'
            );

            // Load record must reflect failure + log the collision.
            Load_Identifier__c reloadLog = [
                SELECT Id, Load_Status__c, Event_File_Content__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            System.assertEquals(
                'Completed with errors',
                reloadLog.Load_Status__c,
                'Load with any skipped rows must be marked Completed with errors'
            );
            System.assert(
                reloadLog.Event_File_Content__c != null &&
                    reloadLog.Event_File_Content__c.contains('221101') &&
                    reloadLog.Event_File_Content__c.contains('SKIPPED'),
                'Event_File_Content__c must contain the collision log for 221101'
            );
        }
    }

    /**
     * PFS-400 partial-failure: when one row in a multi-policy payload collides
     * but the rest are clean, only the colliding row is skipped — the rest
     * load normally and the status is Completed with errors.
     */
    @isTest
    static void shouldProcessRemainingRowsWhenOneRowCollides() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        System.runAs(user) {
            Account carrier = new Account(Name = 'Test Carrier');
            insert carrier;

            Contact contactA = new Contact(
                FirstName = 'Owner',
                LastName = 'A',
                AccountId = carrier.Id
            );
            Contact contactB = new Contact(
                FirstName = 'Inbound',
                LastName = 'B',
                AccountId = carrier.Id
            );
            insert new List<Contact>{ contactA, contactB };

            // Contact A's pre-existing record on policy X (collision target).
            insert new Life_Policy__c(
                Name = 'Existing-Main-X',
                Policy_Number__c = 'X',
                Insured_Person__c = contactA.Id
            );

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                Name = 'Partial Load'
            );
            insert loadIdentifier;

            // Two policies inbound for Contact B: X collides, Y is clean.
            HarHabituchWrapper.PolicyPayload colliding = new HarHabituchWrapper.PolicyPayload();
            colliding.POLICY_NUMBER = 'X';
            colliding.COMPANY = 'Test Carrier';
            colliding.TAG = 'HEALTH';
            colliding.PRODUCT_TYPE = 'Health Insurance';
            colliding.MAIN_BRANCH = 'Main';
            colliding.ACTIVE = '1';
            colliding.Covers = new List<HarHabituchWrapper.Covers>();

            HarHabituchWrapper.PolicyPayload clean = new HarHabituchWrapper.PolicyPayload();
            clean.POLICY_NUMBER = 'Y';
            clean.COMPANY = 'Test Carrier';
            clean.TAG = 'HEALTH';
            clean.PRODUCT_TYPE = 'Health Insurance';
            clean.MAIN_BRANCH = 'Main';
            clean.ACTIVE = '1';
            clean.Covers = new List<HarHabituchWrapper.Covers>();

            Test.startTest();
            HarHabitohInsertionController controller = new HarHabitohInsertionController(
                loadIdentifier,
                contactB.Id,
                new List<HarHabituchWrapper.PolicyPayload>{ colliding, clean }
            );
            controller.execute(null);
            Test.stopTest();

            List<Life_Policy__c> bPolicies = [
                SELECT Id, Policy_Number__c
                FROM Life_Policy__c
                WHERE Insured_Person__c = :contactB.Id
            ];
            System.assertEquals(
                1,
                bPolicies.size(),
                'Contact B must have exactly one new policy (Y), not the collision X'
            );
            System.assertEquals(
                'Y',
                bPolicies[0].Policy_Number__c,
                'Contact B new policy must be Y (the clean one)'
            );

            Load_Identifier__c reloadLog = [
                SELECT Id, Load_Status__c, Event_File_Content__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            System.assertEquals(
                'Completed with errors',
                reloadLog.Load_Status__c,
                'Load with partial failures must be marked Completed with errors'
            );
            System.assert(
                reloadLog.Event_File_Content__c != null &&
                reloadLog.Event_File_Content__c.contains('X'),
                'Event_File_Content__c must log the collision on X'
            );
        }
    }

    /**
     * PFS-400 happy path: same Contact resends a known policy → existing record
     * is updated (refresh), not duplicated, and the load is Completed.
     */
    @isTest
    static void shouldUpdateWhenSameContactReceivesSamePolicyAgain() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        System.runAs(user) {
            Account carrier = new Account(Name = 'Test Carrier');
            insert carrier;

            Contact contactA = new Contact(
                FirstName = 'Owner',
                LastName = 'A',
                AccountId = carrier.Id
            );
            insert contactA;

            Life_Policy__c existing = new Life_Policy__c(
                Name = 'Existing-X',
                Policy_Number__c = 'X',
                Insured_Person__c = contactA.Id,
                Data_Validity_Date__c = Date.today().addDays(-30)
            );
            insert existing;

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                Name = 'Refresh Load'
            );
            insert loadIdentifier;

            HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
            policy.POLICY_NUMBER = 'X';
            policy.COMPANY = 'Test Carrier';
            policy.TAG = 'HEALTH';
            policy.PRODUCT_TYPE = 'Health';
            policy.MAIN_BRANCH = 'Main';
            policy.ACTIVE = '1';
            policy.Covers = new List<HarHabituchWrapper.Covers>();

            Test.startTest();
            HarHabitohInsertionController controller = new HarHabitohInsertionController(
                loadIdentifier,
                contactA.Id,
                new List<HarHabituchWrapper.PolicyPayload>{ policy }
            );
            controller.execute(null);
            Test.stopTest();

            List<Life_Policy__c> aPolicies = [
                SELECT Id, Data_Validity_Date__c
                FROM Life_Policy__c
                WHERE Insured_Person__c = :contactA.Id
            ];
            System.assertEquals(
                1,
                aPolicies.size(),
                'Same Contact + same policy must update, not duplicate'
            );
            System.assertEquals(
                Date.today(),
                aPolicies[0].Data_Validity_Date__c,
                'Data_Validity_Date must be refreshed to today'
            );

            Load_Identifier__c reloadLog = [
                SELECT Load_Status__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            System.assertEquals('Completed', reloadLog.Load_Status__c);
        }
    }

    /**
     * PFS-400 orphan handling: if the loose query returns a Life_Policy with
     * null Insured_Person__c AND null Potential__c (legacy orphan), we cannot
     * classify ownership. The fix inserts a new record under the inbound
     * Contact and logs the orphan (does not touch the orphan record).
     */
    @isTest
    static void shouldInsertAndLogWhenOrphanRecordMatches() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        System.runAs(user) {
            Account carrier = new Account(Name = 'Test Carrier');
            insert carrier;

            Contact contactA = new Contact(
                FirstName = 'Inbound',
                LastName = 'A',
                AccountId = carrier.Id
            );
            insert contactA;

            Life_Policy__c orphan = new Life_Policy__c(
                Name = 'Orphan-Z',
                Policy_Number__c = 'Z',
                Insured_Person__c = null,
                Potential__c = null
            );
            insert orphan;

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                Name = 'Orphan Load'
            );
            insert loadIdentifier;

            HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
            policy.POLICY_NUMBER = 'Z';
            policy.COMPANY = 'Test Carrier';
            policy.TAG = 'HEALTH';
            policy.PRODUCT_TYPE = 'Health';
            policy.MAIN_BRANCH = 'Main';
            policy.ACTIVE = '1';
            policy.Covers = new List<HarHabituchWrapper.Covers>();

            Test.startTest();
            HarHabitohInsertionController controller = new HarHabitohInsertionController(
                loadIdentifier,
                contactA.Id,
                new List<HarHabituchWrapper.PolicyPayload>{ policy }
            );
            controller.execute(null);
            Test.stopTest();

            Life_Policy__c reloadOrphan = [
                SELECT Id, Insured_Person__c, Potential__c
                FROM Life_Policy__c
                WHERE Id = :orphan.Id
            ];
            System.assertEquals(
                null,
                reloadOrphan.Insured_Person__c,
                'Orphan must remain unowned'
            );

            List<Life_Policy__c> aPolicies = [
                SELECT Id
                FROM Life_Policy__c
                WHERE Insured_Person__c = :contactA.Id
            ];
            System.assertEquals(
                1,
                aPolicies.size(),
                'Contact A must get a fresh new policy when orphan matches'
            );

            Load_Identifier__c reloadLog = [
                SELECT Load_Status__c, Event_File_Content__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            System.assertEquals(
                'Completed',
                reloadLog.Load_Status__c,
                'Orphan-insert is not a failure → status remains Completed'
            );
            System.assert(
                reloadLog.Event_File_Content__c != null &&
                reloadLog.Event_File_Content__c.contains('orphan'),
                'Event_File_Content__c must log the orphan match'
            );
        }
    }

    /**
     * PFS-398 catch path: when execute() encounters an uncaught exception, the
     * load record must be marked Failed and the exception message persisted to
     * Event_File_Content__c (instead of staying at 'Waiting For Data').
     * Triggered here by passing a null policies list, which throws NPE inside
     * handleContact's payload loop.
     */
    @isTest
    static void shouldMarkLoadAsFailedWhenExecuteThrows() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        System.runAs(user) {
            Account carrier = new Account(Name = 'Test Carrier');
            insert carrier;

            Contact contactA = new Contact(
                FirstName = 'Throw',
                LastName = 'Test',
                AccountId = carrier.Id
            );
            insert contactA;

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                Name = 'Throwing Load',
                Load_Status__c = 'Waiting For Data'
            );
            insert loadIdentifier;

            Test.startTest();
            // Force NPE inside handleContact by passing null policies.
            HarHabitohInsertionController controller = new HarHabitohInsertionController(
                loadIdentifier,
                contactA.Id,
                null
            );
            controller.execute(null);
            Test.stopTest();

            Load_Identifier__c reloadLog = [
                SELECT Load_Status__c, Event_File_Content__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            System.assertEquals(
                'Failed',
                reloadLog.Load_Status__c,
                'Uncaught exception must mark the load as Failed'
            );
            System.assert(
                reloadLog.Event_File_Content__c != null &&
                reloadLog.Event_File_Content__c.contains('Uncaught exception'),
                'Event_File_Content__c must persist the exception message'
            );
        }
    }

    @isTest
    static void testNotificationPublished() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create test data for Contact and Finance Consultation
                Account carrier = new Account(Name = 'Test Carrier');
                insert carrier;

                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact',
                    AccountId = carrier.Id
                );
                insert testContact;

                ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;

                HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
                policy.POLICY_NUMBER = '12345';
                policy.COMPANY = 'Test Carrier';
                policy.TAG = 'HEALTH';
                policy.PRODUCT_TYPE = 'Health Insurance';
                policy.MAIN_BRANCH = 'Main Branch';
                policy.ACTIVE = 'Active';
                policy.Covers = new List<HarHabituchWrapper.Covers>();

                HarHabituchWrapper.Covers cover1 = new HarHabituchWrapper.Covers();
                cover1.PLAN_CLASTIFIED = '1';
                cover1.END_DATE = '2025-12-31';
                cover1.START_DATE = '2025-01-01';
                cover1.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover1.SECONDARY_BRANCH = 'Cover 1';
                policy.Covers.add(cover1);

                List<HarHabituchWrapper.PolicyPayload> policies = new List<HarHabituchWrapper.PolicyPayload>{
                    policy
                };

                Test.startTest();
                HarHabitohInsertionController controller = new HarHabitohInsertionController(
                    loadIdentifier,
                    testContact.Id,
                    policies
                );
                controller.execute(null);
                Test.stopTest();

                // Verify Notification
                // You may need to assert the NotificationPublisher behavior here if you want to verify the published notifications.
                // As this involves an external system or mock behavior, it's hard to validate without integration.
            }
        }
    }

    /**
     * Carrier-lookup miss: payload uses a COMPANY string that doesn't match
     * any Insurance_Companies Account (and the normalization fallback can't
     * recover it either). The row must still be inserted (we don't want to
     * lose policy data), the Carrier__c is null, the load goes to
     * "Completed with errors", and Event_File_Content__c carries the
     * carrier-miss section so ops can triage which COMPANY string was off.
     */
    @isTest
    static void shouldLogCarrierMissAndInsertWithNullCarrier() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];
        System.runAs(user) {
            Contact testContact = new Contact(
                FirstName = 'Carrier',
                LastName = 'MissTest'
            );
            insert testContact;

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                Name = 'Carrier Miss Load'
            );
            insert loadIdentifier;

            HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
            policy.POLICY_NUMBER = 'NULLCARRIER1';
            policy.COMPANY = 'Unknown Carrier That Does Not Exist בע"מ';
            policy.TAG = 'ELEMENTARY';
            policy.PRODUCT_TYPE = 'Car Insurance';
            policy.MAIN_BRANCH = 'Main';
            policy.ACTIVE = '1';
            policy.Covers = new List<HarHabituchWrapper.Covers>();

            Test.startTest();
            new HarHabitohInsertionController(
                    loadIdentifier,
                    testContact.Id,
                    new List<HarHabituchWrapper.PolicyPayload>{ policy }
                )
                .execute(null);
            Test.stopTest();

            ProFin__Load_Identifier__c reloadLog = [
                SELECT Id, Load_Status__c, Event_File_Content__c
                FROM ProFin__Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            System.assertEquals(
                'Completed with errors',
                reloadLog.Load_Status__c,
                'Unresolved carrier must flip the load to Completed with errors'
            );
            System.assert(
                reloadLog.Event_File_Content__c != null &&
                reloadLog.Event_File_Content__c.contains(
                    '=== Carrier Lookup Miss Log ==='
                ),
                'Event_File_Content__c must record the carrier-miss section'
            );
            System.assert(
                reloadLog.Event_File_Content__c.contains('NULLCARRIER1'),
                'Carrier-miss log must reference the failing policy number'
            );

            // Policy and Input record must still exist — we don't drop data
            // just because the carrier couldn't be resolved.
            List<ProFin__Elementary_Policy__c> elems = [
                SELECT Id, ProFin__Insurance_Company__c
                FROM ProFin__Elementary_Policy__c
                WHERE ProFin__Policy_Number__c = 'NULLCARRIER1'
            ];
            System.assertEquals(
                1,
                elems.size(),
                'Elementary policy must still be inserted with null carrier'
            );
            System.assertEquals(
                null,
                elems[0].ProFin__Insurance_Company__c,
                'Carrier link must be null when lookup misses'
            );
        }
    }

    /**
     * Punctuation-drift fallback: BMC stores the IDI Account with no spaces
     * between the periods in the initials ("איי.די.איי. חברה לביטוח בע\"מ"),
     * but Har Habituch sends it with spaces. The normalized fallback in
     * ProdukziaWrapper.getCarrierId must still match → no carrier miss, load
     * is plain "Completed".
     */
    @isTest
    static void shouldMatchCarrierAcrossPunctuationDrift() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Id carrierRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();
            insert new Account(
                Name = 'איי.די.איי. חברה לביטוח בע"מ',
                Vat_Number__c = '513910703',
                Carrier_Email__c = 'idi-drift@test.com',
                Mobile_Phone__c = '0500000099',
                RecordTypeId = carrierRecordTypeId
            );
        }
        ProdukziaWrapper.cachedCarriers = null;
        System.runAs(user) {
            Contact testContact = new Contact(
                FirstName = 'Drift',
                LastName = 'Test'
            );
            insert testContact;

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                Name = 'Drift Load'
            );
            insert loadIdentifier;

            HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
            policy.POLICY_NUMBER = 'DRIFT1';
            policy.COMPANY = 'איי. די. איי. חברה לביטוח בע"מ';
            policy.TAG = 'ELEMENTARY';
            policy.PRODUCT_TYPE = 'Car Insurance';
            policy.MAIN_BRANCH = 'Main';
            policy.ACTIVE = '1';
            policy.Covers = new List<HarHabituchWrapper.Covers>();

            Test.startTest();
            new HarHabitohInsertionController(
                    loadIdentifier,
                    testContact.Id,
                    new List<HarHabituchWrapper.PolicyPayload>{ policy }
                )
                .execute(null);
            Test.stopTest();

            ProFin__Load_Identifier__c reloadLog = [
                SELECT Id, Load_Status__c, Event_File_Content__c
                FROM ProFin__Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            System.assertEquals(
                'Completed',
                reloadLog.Load_Status__c,
                'Punctuation drift between source and Account name must still resolve cleanly'
            );
            List<ProFin__Elementary_Policy__c> elems = [
                SELECT Id, ProFin__Insurance_Company__c
                FROM ProFin__Elementary_Policy__c
                WHERE ProFin__Policy_Number__c = 'DRIFT1'
            ];
            System.assertEquals(1, elems.size(), 'Policy must be inserted');
            System.assertNotEquals(
                null,
                elems[0].ProFin__Insurance_Company__c,
                'Normalized fallback must populate the carrier link'
            );
        }
    }
}