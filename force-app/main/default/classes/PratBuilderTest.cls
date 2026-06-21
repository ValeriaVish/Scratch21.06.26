@isTest
public class PratBuilderTest {
    @testSetup
    static void setupTestData() {
        UserWithPermissionSet.createSystemAdministartorWithAssignedPermissionSet();

        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account carrier = new Account(Name = 'Test Carrier');
                insert carrier;

                Account household = new Account(Name = 'Household');
                insert household;

                Contact insured = new Contact(
                    FirstName = 'Insured',
                    LastName = 'Insured',
                    Batch_External_ID__c = '123456'
                );
                insert insured;

                Load_Identifier__c load = new Load_Identifier__c(Name = 'Load');
                insert load;

                Life_Policy__c life = new Life_Policy__c(
                    Name = 'Test Policy',
                    Policy_Number__c = 'POL123'
                );
                insert life;

                Policy_Coverage__c coverage = new Policy_Coverage__c(
                    Name = 'Old Coverage',
                    Life_Policy__c = life.Id
                );
                insert coverage;
            }
        }
    }

    @isTest
    static void testDeleteRelatedPolicyChildren() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Life_Policy__c policy = [
                    SELECT Id, Policy_Number__c
                    FROM Life_Policy__c
                    LIMIT 1
                ];
                PratBuilder builder = new PratBuilder();

                Test.startTest();
                List<SObject> related = builder.deleteRelatedPolicyChildren(
                    policy.Id
                );
                Test.stopTest();

                System.assertEquals(
                    1,
                    related.size(),
                    'Should return the inserted coverage'
                );
            }
        }
    }

    @isTest
    static void testCreateAccount() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                ProdukziaWrapper.YeshutLakoach lakoach = new ProdukziaWrapper.YeshutLakoach();
                lakoach.SHEM_PRATI = 'John';
                lakoach.SHEM_MISHPACHA = 'Doe';
                lakoach.MISPAR_ZIHUY_LAKOACH = '123456789';

                PratBuilder builder = new PratBuilder();
                Account acc = builder.createAccount(lakoach, null, null);

                // Account Name format: "LastName FirstName - משק בית" for Household record type
                System.assertEquals('Doe John - משק בית', acc.Name);
                System.assertEquals('123456789', acc.National_ID__c);
            }
        }
    }

    @isTest
    static void testCreateContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account acc = new Account(
                    Name = 'Household',
                    Batch_External_ID__c = 'A1'
                );
                insert acc;

                ProdukziaWrapper.YeshutMevutach mevutah = new ProdukziaWrapper.YeshutMevutach();
                mevutah.SHEM_PRATI = 'Jane';
                mevutah.SHEM_MISHPACHA = 'Smith';
                mevutah.MISPAR_ZIHUY_LAKOACH = '987654321';
                mevutah.TAARICH_LEYDA = '2024-01-15';
                mevutah.SHEM_YISHUV = 'Tel Aviv';

                PratBuilder builder = new PratBuilder();
                Contact c = builder.createContact(
                    mevutah,
                    acc,
                    null,
                    null,
                    null
                );

                System.assertEquals('Jane', c.FirstName);
                System.assertEquals('Smith', c.LastName);
                System.assertEquals('Tel Aviv', c.MailingCity);
                System.assertEquals('987654321', c.National_ID__c);
            }
        }
    }

    @isTest
    static void testCreatePolicy() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account acc = [
                    SELECT Id, Batch_External_ID__c
                    FROM Account
                    WHERE Name = 'Household'
                    LIMIT 1
                ];
                Contact c = new Contact(
                    LastName = 'Insured',
                    Household__c = acc.Id,
                    Batch_External_ID__c = 'C1'
                );
                insert c;
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
                payload.MISPAR_POLISA_O_HESHBON = 'P111';
                payload.SHEM_TOCHNIT = 'Plan A';
                payload.MPR_MEFITZ_BE_YATZRAN = '1001';

                Map<String, Agent_Number__c> agentMap = new Map<String, Agent_Number__c>();

                PratBuilder builder = new PratBuilder();
                Life_Policy__c policy = builder.createPolicy(
                    payload,
                    acc,
                    c,
                    null,
                    carrier,
                    agentMap,
                    null,
                    null,
                    null
                );

                System.assertEquals('Plan A', policy.Name);
                System.assertEquals('P111', policy.Policy_Number__c);
                System.assertEquals(carrier.Id, policy.Carrier__c);
                System.assertEquals(acc.Id, policy.Household__c);
                System.assertEquals(c.Id, policy.Insured_Person__c);
            }
        }
    }

    @isTest
    static void testCreateCover() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account acc = [
                    SELECT Id, Batch_External_ID__c
                    FROM Account
                    WHERE Name = 'Household'
                    LIMIT 1
                ];
                Contact c = [
                    SELECT Id, Batch_External_ID__c
                    FROM Contact
                    WHERE LastName = 'Insured'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id, Batch_External_ID__c, Policy_Number__c
                    FROM Life_Policy__c
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                ProdukziaWrapper.Kisui kisui = new ProdukziaWrapper.Kisui();
                kisui.SHEM_KISUI_YATZRAN = 'Coverage A';
                kisui.KOD_ISHUN = 'N';
                kisui.SCHUM_BITUACH = '5000';
                kisui.TAARICH_TCHILAT_KISUY = '2025-01-01';

                PratBuilder builder = new PratBuilder();
                Policy_Coverage__c cover = builder.createCover(
                    kisui,
                    policy,
                    acc,
                    c,
                    carrier,
                    null
                );

                System.assertEquals('Coverage A', cover.Name);
                System.assertEquals('N', cover.Smoking_Status__c);
                System.assertEquals(5000, cover.Insured_Amount_Cur__c);
                System.assertEquals(policy.Id, cover.Life_Policy__c);
            }
        }
    }

    @isTest
    static void testCreatePolicy_existPolicyAndAgentMissingFields_doesNotThrow() {
        // Regression for SObjectException on Life_Policy__c.Sell_Rep__c and
        // Agent_Number__c.Agent__c. PoliciesBatchProcessor's SOQL doesn't
        // include those fields, so reading them used to throw and abort the
        // whole chunk. createPolicy must tolerate both being absent from
        // the queried row via getPopulatedFieldsAsMap().
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        System.runAs(users[0]) {
            Account acc = [
                SELECT Id, Batch_External_ID__c
                FROM Account
                WHERE Name = 'Household'
                LIMIT 1
            ];
            Contact c = new Contact(
                LastName = 'NoSellRep',
                Household__c = acc.Id,
                Batch_External_ID__c = 'C-NSR'
            );
            insert c;
            Id rtInsurance = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();
            Account carrier = new Account(
                Name = 'NSR Insurance',
                RecordTypeId = rtInsurance,
                Carrier_Email__c = 'nsr-carrier@test.com',
                Vat_Number__c = '999000111'
            );
            insert carrier;

            Life_Policy__c seed = new Life_Policy__c(
                Name = 'SeedNoSellRep',
                Policy_Number__c = 'SEED-NSR'
            );
            insert seed;

            // Re-query WITHOUT Sell_Rep__c. Other fields createPolicy reads
            // (Household__c, Insured_Person__c, Batch_External_ID__c, …)
            // are included so the test isolates the Sell_Rep__c fix.
            Life_Policy__c existPolicy = [
                SELECT
                    Id,
                    Policy_Number__c,
                    Batch_External_ID__c,
                    Household__c,
                    Household__r.National_ID__c,
                    Insured_Person__c,
                    Insured_Person__r.National_ID__c
                FROM Life_Policy__c
                WHERE Id = :seed.Id
                LIMIT 1
            ];

            Id rtAgency = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Agency')
                .getRecordTypeId();
            Account profitCenter = new Account(
                Name = 'Test Agency',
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

            // Re-query WITHOUT Agent__c — mirrors PoliciesBatchProcessor.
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
            payload.SHEM_TOCHNIT = 'Plan';
            payload.MPR_MEFITZ_BE_YATZRAN = '4242';

            Map<String, Agent_Number__c> agentMap = new Map<String, Agent_Number__c>{
                '4242' => agentRow
            };

            PratBuilder builder = new PratBuilder();

            Test.startTest();
            Life_Policy__c result;
            try {
                result = builder.createPolicy(
                    payload,
                    acc,
                    c,
                    existPolicy,
                    carrier,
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
            System.assertEquals('POL-NSR', result.Policy_Number__c);
            System.assertEquals(
                agentRow.Id,
                result.Agent_Number__c,
                'Agent lookup was set on the policy'
            );
        }
    }

    @isTest
    static void testCreateInput() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Household'
                    LIMIT 1
                ];
                Contact c = [
                    SELECT Id
                    FROM Contact
                    WHERE LastName = 'Insured'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id, Policy_Number__c
                    FROM Life_Policy__c
                    LIMIT 1
                ];
                Load_Identifier__c load = [
                    SELECT Id, Name
                    FROM Load_Identifier__c
                    WHERE Name = 'Load'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                PratBuilder builder = new PratBuilder();
                Input_From_External_System__c input = builder.createInput(
                    load.Id,
                    policy,
                    acc,
                    c,
                    carrier
                );

                System.assertEquals(load.Id, input.Load_Identifier_Lookup__c);
                System.assertEquals(policy.Id, input.Life_Policy__c);
                System.assertEquals(acc.Id, input.Household__c);
                System.assertEquals(c.Id, input.Insured_Person__c);
                System.assertEquals(carrier.Id, input.Carrier__c);
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Sentinel-expansion tests (Issue 2 — PratBuilder path)
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * PratBuilder.setStringFields must skip the full PARSER_SENTINELS set for
     * restricted picklist fields (e.g. Gender__c).  This mirrors the
     * MislakaBuilder contract and ensures the Produkzia path doesn't regress.
     */
    @isTest
    static void testCreateContact_sentinelValuesLeavePicklistFieldsNull() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        System.runAs(users[0]) {
            Account household = [
                SELECT Id
                FROM Account
                WHERE Name = 'Household'
                LIMIT 1
            ];
            PratBuilder builder = new PratBuilder();

            List<String> sentinels = new List<String>{
                'Unknown', 'N/A', 'na', 'None', 'null', 'undefined', '-', '--'
            };

            for (String sentinel : sentinels) {
                ProdukziaWrapper.YeshutMevutach mevutah =
                    new ProdukziaWrapper.YeshutMevutach();
                mevutah.MISPAR_ZIHUY_LAKOACH = '123456789';
                mevutah.SHEM_PRATI = 'Test';
                mevutah.SHEM_MISHPACHA = 'Sentinel';
                mevutah.MIN = sentinel; // → Gender__c (restricted picklist)

                Contact c = builder.createContact(
                    mevutah,
                    new Account(Id = household.Id),
                    null,
                    null,
                    null
                );

                System.assertEquals(
                    null,
                    c.Gender__c,
                    'PratBuilder: Gender__c must be null for sentinel "' + sentinel + '"'
                );
            }
        }
    }
}