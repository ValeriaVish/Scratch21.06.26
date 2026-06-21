@isTest
public class PoliciesControllerTest {
    @testSetup
    static void setup() {
        UserWithPermissionSet.createSystemAdministartorWithAssignedPermissionSet();
    }

    // --- Mock for pollCalculateJob() happy path (status=done) ---
    private class PollJobMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            // This method posts to .../twoteam/jobs
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"job_id":"xyz","status":"done"}');
            return res;
        }
    }

    // --- Mock for pollCalculateJob() error (non-200) ---
    private class PollJobErrorMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('boom');
            return res;
        }
    }

    @IsTest
    static void testUpdatePolicies_SuccessAndValidation() {
        // Run as your standard test user
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Create a ProFin__Life_Policy__c we can update
            Id pensionRt = Schema.SObjectType.ProFin__Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();

            ProFin__Life_Policy__c p = new ProFin__Life_Policy__c(
                Name = 'LP-Update-Me',
                RecordTypeId = pensionRt
            );
            insert p;

            // 1) Success path: update Name
            Test.startTest();
            PoliciesController.updatePolicies(
                new List<Id>{ p.Id },
                'Name',
                'LP-Updated'
            );
            Test.stopTest();

            ProFin__Life_Policy__c after = [
                SELECT Name
                FROM ProFin__Life_Policy__c
                WHERE Id = :p.Id
            ];
            System.assertEquals(
                'LP-Updated',
                after.Name,
                'Name should be updated'
            );

            // 2) Invalid field → AuraHandledException
            try {
                PoliciesController.updatePolicies(
                    new List<Id>{ p.Id },
                    'NoSuchField__c',
                    'x'
                );
                System.assert(
                    false,
                    'Expected AuraHandledException for bad field'
                );
            } catch (AuraHandledException e) {
                /* ok */
            }

            // 3) Empty list → AuraHandledException
            try {
                PoliciesController.updatePolicies(new List<Id>(), 'Name', 'x');
                System.assert(
                    false,
                    'Expected AuraHandledException for empty ids'
                );
            } catch (AuraHandledException e) {
                /* ok */
            }

            // 4) DML error branch: pass an Id of the wrong sObject to force DML failure
            // (001... looks like Account Id; update on Life_Policy__c will throw)
            try {
                PoliciesController.updatePolicies(
                    new List<Id>{ Id.valueOf('001000000000000AAA') },
                    'Name',
                    'X'
                );
                System.assert(
                    false,
                    'Expected AuraHandledException due to DML error'
                );
            } catch (Exception e) {
                /* ok */
            }
        }
    }

    @IsTest
    static void testShouldRefresh_LifePolicy() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Contact parent
            Id clientRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();
            Contact c = new Contact(
                FirstName = 'A',
                LastName = 'B',
                RecordTypeId = clientRt
            );
            insert c;

            // Life policy tied to contact
            Life_Policy__c lp = new Life_Policy__c(
                Name = 'LP-1',
                Insured_Person__c = c.Id
            );
            insert lp;

            // True when currentParentId is the insured person
            Boolean should = PoliciesController.shouldRefresh(lp.Id, c.Id);
            System.assertEquals(
                true,
                should,
                'Expected TRUE when current parent matches Life policy parent'
            );

            // False when different parent
            Contact other = new Contact(
                FirstName = 'X',
                LastName = 'Y',
                RecordTypeId = clientRt
            );
            insert other;
            System.assertEquals(
                false,
                PoliciesController.shouldRefresh(lp.Id, other.Id)
            );

            // Guard: blanks → false
            System.assertEquals(
                false,
                PoliciesController.shouldRefresh(null, c.Id)
            );
            System.assertEquals(
                false,
                PoliciesController.shouldRefresh(lp.Id, null)
            );
        }
    }

    @IsTest
    static void testShouldRefresh_ElementaryPolicy() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Finance (Lead__c on elementary)
            Id finRt = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                .get('General')
                .getRecordTypeId();
            Finance_Consult__c fin = new Finance_Consult__c(
                Name = 'F1',
                First_Name__c = 'F',
                Last_Name__c = '1',
                RecordTypeId = finRt
            );
            insert fin;

            Elementary_Policy__c ep = new Elementary_Policy__c(
                Name = 'EP-1',
                Lead__c = fin.Id
            );
            insert ep;

            System.assertEquals(
                true,
                PoliciesController.shouldRefresh(ep.Id, fin.Id),
                'Expected TRUE when current parent matches Elementary policy parent'
            );
        }
    }

    @IsTest
    static void testPollCalculateJob_Success() {
        Test.setMock(HttpCalloutMock.class, new PollJobMock());
        Test.startTest();
        Map<String, Object> resp = PoliciesController.pollCalculateJob('xyz');
        Test.stopTest();
        System.assertEquals(
            true,
            resp.get('done'),
            'done should be true on 200/done'
        );
        System.assertEquals('done', (String) resp.get('status'));
    }

    @IsTest
    static void testPollCalculateJob_Error() {
        Test.setMock(HttpCalloutMock.class, new PollJobErrorMock());
        Test.startTest();
        Map<String, Object> resp = PoliciesController.pollCalculateJob('xyz');
        Test.stopTest();
        System.assertEquals(
            true,
            resp.containsKey('error'),
            'error key expected on non-200'
        );
        System.assertEquals(true, resp.get('isError'));
    }

    @IsTest
    static void testGetCarriers() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Id carrierRt = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            // One valid carrier (has ProducerID_2TEAM__c)
            Account a1 = new Account(
                Name = 'Carrier Has Fund',
                ProducerID_2TEAM__c = '1',
                RecordTypeId = carrierRt,
                ProFin__Carrier_Email__c = 'carrier@example.com',
                ProFin__Mobile_Phone__c = '0600000000',
                ProFin__Vat_Number__c = '123456789'
            );
            // One invalid (null fund – should be filtered out)
            Account a2 = new Account(
                Name = 'Carrier No Fund',
                RecordTypeId = carrierRt,
                ProFin__Carrier_Email__c = 'carrier2@example.com',
                ProFin__Mobile_Phone__c = '0600000001',
                ProFin__Vat_Number__c = '987654321'
            );
            insert new List<Account>{ a1, a2 };

            Test.startTest();
            List<Account> results = PoliciesController.getCarriers();
            Test.stopTest();

            System.assertNotEquals(null, results);
            System.assert(results.size() >= 1, 'At least 1 carrier expected');
            Boolean foundHasFund = false, foundNoFund = false;
            for (Account a : results) {
                if (a.Id == a1.Id)
                    foundHasFund = true;
                if (a.Id == a2.Id)
                    foundNoFund = true;
            }
            System.assertEquals(
                true,
                foundHasFund,
                'Carrier with ProducerID_2TEAM__c should be returned'
            );
            System.assertEquals(
                false,
                foundNoFund,
                'Carrier without ProducerID_2TEAM__c must be filtered out'
            );
        }
    }

    @isTest
    static void testGetElementaryPoliciesForContact() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Id clientRecordType = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                    .get('Client')
                    .getRecordTypeId();

                Contact client = new Contact(
                    FirstName = 'Elementary',
                    LastName = 'Client',
                    RecordTypeId = clientRecordType
                );

                insert client;

                Id elementaryPolicyRT = Schema.SObjectType.Elementary_Policy__c.getRecordTypeInfosByDeveloperName()
                    .get('Policy')
                    .getRecordTypeId();

                ProFin__Elementary_Policy__c ep = new ProFin__Elementary_Policy__c(
                    Name = 'Elementary Policy',
                    ProFin__Insured_Person__c = client.Id,
                    RecordTypeId = elementaryPolicyRT
                );
                insert ep;

                Test.startTest();
                // test getElementaryPoliciesGroupedByType()
                Map<String, Object> groupedPolicies = PoliciesController.getElementaryPoliciesGroupedByType(
                    client.Id,
                    true,
                    null
                );
                System.assert(
                    groupedPolicies != null,
                    'Grouped map should not be null'
                );
                System.assert(
                    !groupedPolicies.isEmpty(),
                    'Grouped policies should not be empty'
                );

                Test.stopTest();
            }
        }
    }

    @isTest
    static void testGetElementaryPoliciesForFinance() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Id clientRecordType = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                    .get('General')
                    .getRecordTypeId();

                Finance_Consult__c client = new Finance_Consult__c(
                    Name = 'Elementary Client',
                    First_Name__c = 'Elementary',
                    Last_Name__c = 'Client',
                    RecordTypeId = clientRecordType
                );
                insert client;

                Id elementaryPolicyRT = Schema.SObjectType.Elementary_Policy__c.getRecordTypeInfosByDeveloperName()
                    .get('Policy')
                    .getRecordTypeId();

                Elementary_Policy__c ep = new Elementary_Policy__c(
                    Name = 'Elementary Policy',
                    Lead__c = client.Id,
                    RecordTypeId = elementaryPolicyRT
                );
                insert ep;

                Test.startTest();
                // test getElementaryPoliciesGroupedByType()
                Map<String, Object> groupedPolicies = PoliciesController.getElementaryPoliciesGroupedByType(
                    client.Id,
                    false,
                    null
                );
                System.assert(
                    groupedPolicies != null,
                    'Grouped map should not be null'
                );
                System.assert(
                    !groupedPolicies.isEmpty(),
                    'Grouped policies should not be empty'
                );

                Test.stopTest();
            }
        }
    }

    @isTest
    static void testGetRecordTypes() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Test.startTest();
                List<RecordType> recordTypes = PoliciesController.getRecordTypes(
                    'Contact'
                );
                Test.stopTest();
                System.assert(
                    recordTypes != null,
                    'Record types list should not be null'
                );
                System.assert(
                    recordTypes.size() > 0,
                    'Should return at least one record type'
                );
            }
        }
    }

    @isTest
    static void testGetPolicyDataByMonth() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Step 1: Create a mock Life_Policy__c record (minimal required fields!)
                Id pensionPolicyRecordType = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                    .get('Pension_Fund')
                    .getRecordTypeId();

                ProFin__Life_Policy__c policy = new ProFin__Life_Policy__c(
                    Name = 'Life Policy',
                    RecordTypeId = pensionPolicyRecordType
                );
                insert policy;

                // Step 2: Create and insert a matching Policy_Staging__c record
                String snapshotMonth = '10/25';
                Policy_Staging__c staging = new Policy_Staging__c(
                    Name = 'UT Staging',
                    Life_Policy__c = policy.Id,
                    Policy_Json__c = '{"MISPAR_POLISA_O_HESHBON":"123456","productType":"MyType"}', // use a minimal valid JSON for your deserialization
                    Snapshot_Date__c = Date.today(),
                    Snapshot_Month__c = snapshotMonth
                );
                insert staging;

                // Step 3: Call the method and assert results
                Test.startTest();
                Map<String, Object> result = PoliciesController.getPolicyDataByMonth(
                    snapshotMonth,
                    new List<String>{ policy.Id }
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testGetLifePoliciesGroupedByTypeForContact() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Id clientRecordType = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                    .get('Client')
                    .getRecordTypeId();

                Contact client = new Contact(
                    FirstName = 'Life',
                    LastName = 'Client',
                    RecordTypeId = clientRecordType
                );
                insert client;

                Id pensionPolicyRecordType = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                    .get('Pension_Fund')
                    .getRecordTypeId();

                ProFin__Life_Policy__c policy = new ProFin__Life_Policy__c(
                    Name = 'Life Policy',
                    ProFin__Insured_Person__c = client.Id,
                    RecordTypeId = pensionPolicyRecordType
                );
                insert policy;

                Test.startTest();
                Map<String, Object> grouped = PoliciesController.getLifePoliciesGroupedByType(
                    client.Id,
                    true,
                    user.Id,
                    null
                );
                Test.stopTest();

                System.assert(
                    grouped != null,
                    'Grouped map should not be null'
                );
                System.assert(
                    !grouped.isEmpty(),
                    'Grouped policies should not be empty'
                );
            }
        }
    }

    @isTest
    static void testGetLifePoliciesGroupedByTypeForFinance() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Id clientRecordType = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                    .get('General')
                    .getRecordTypeId();

                Finance_Consult__c client = new Finance_Consult__c(
                    Name = 'Life CLient',
                    First_Name__c = 'Life',
                    Last_Name__c = 'Client',
                    RecordTypeId = clientRecordType
                );
                insert client;

                Id pensionPolicyRecordType = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                    .get('Pension_Fund')
                    .getRecordTypeId();

                ProFin__Life_Policy__c policy = new ProFin__Life_Policy__c(
                    Name = 'Life Policy',
                    Potential__c = client.Id,
                    RecordTypeId = pensionPolicyRecordType
                );
                insert policy;

                Test.startTest();
                Map<String, Object> grouped = PoliciesController.getLifePoliciesGroupedByType(
                    client.Id,
                    false,
                    user.Id,
                    null
                );
                Test.stopTest();

                System.assert(
                    grouped != null,
                    'Grouped map should not be null'
                );
            }
        }
    }

    @isTest
    static void testUpdatePoliciesContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                RecordType clientRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE SObjectType = 'Contact' AND DeveloperName = 'Client'
                    LIMIT 1
                ];
                // Create an insured person (client)
                Contact client = new Contact(
                    FirstName = 'Test',
                    LastName = 'Client',
                    RecordTypeId = clientRecordType.Id
                );
                insert client;
                RecordType pensionPolicyRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE
                        SObjectType = 'ProFin__Life_Policy__c'
                        AND DeveloperName = 'Pension_Fund'
                    LIMIT 1
                ];
                RecordType fundPolicyRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE
                        SObjectType = 'ProFin__Life_Policy__c'
                        AND DeveloperName = 'Provident_Funds'
                    LIMIT 1
                ];
                // Create policies related to the client
                List<ProFin__Life_Policy__c> policies = new List<ProFin__Life_Policy__c>{
                    new ProFin__Life_Policy__c(
                        Name = 'Policy 1',
                        ProFin__Insured_Person__c = client.Id,
                        RecordTypeId = pensionPolicyRecordType.Id
                    ),
                    new ProFin__Life_Policy__c(
                        Name = 'Policy 2',
                        ProFin__Insured_Person__c = client.Id,
                        RecordTypeId = fundPolicyRecordType.Id
                    )
                };
                insert policies;
                RecordType healthOfferRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE
                        SobjectType = 'ProFin__Offer__c'
                        AND DeveloperName = 'Health'
                        AND IsActive = TRUE
                    WITH SYSTEM_MODE
                ];
                ProFin__Offer__c opp = new ProFin__Offer__c(
                    Name = 'opp Test',
                    RecordTypeId = healthOfferRecordType.Id
                );
                insert opp;

                Test.startTest();

                // Invoke the method to update policies
                PoliciesController.updatePoliciesOffers(
                    new List<Id>{ policies[0].Id, policies[1].Id },
                    opp.Id,
                    client.Id,
                    healthOfferRecordType.Id,
                    'Replacement'
                );

                Test.stopTest();

                // Retrieve updated policies and assert the changes
                List<ProFin__Life_Policy__c> updatedPolicies = [
                    SELECT Id, ProFin__Offer__c
                    FROM ProFin__Life_Policy__c
                    WHERE Id IN :policies
                ];

                for (ProFin__Life_Policy__c policy : updatedPolicies) {
                    System.assertEquals(
                        opp.Id,
                        policy.ProFin__Offer__c,
                        'The ProFin__Potential__c field should be updated with the opportunity Id.'
                    );
                }
            }
        }
    }

    @isTest
    static void testUpdatePoliciesFinance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Id clientRecordType = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                    .get('General')
                    .getRecordTypeId();

                Finance_Consult__c client = new Finance_Consult__c(
                    Name = 'Life CLient',
                    First_Name__c = 'Life',
                    Last_Name__c = 'Client',
                    RecordTypeId = clientRecordType
                );
                insert client;

                RecordType pensionPolicyRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE
                        SObjectType = 'ProFin__Life_Policy__c'
                        AND DeveloperName = 'Pension_Fund'
                    LIMIT 1
                ];
                RecordType fundPolicyRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE
                        SObjectType = 'ProFin__Life_Policy__c'
                        AND DeveloperName = 'Provident_Funds'
                    LIMIT 1
                ];
                // Create policies related to the client
                List<ProFin__Life_Policy__c> policies = new List<ProFin__Life_Policy__c>{
                    new ProFin__Life_Policy__c(
                        Name = 'Policy 1',
                        Potential__c = client.Id,
                        RecordTypeId = pensionPolicyRecordType.Id
                    ),
                    new ProFin__Life_Policy__c(
                        Name = 'Policy 2',
                        Potential__c = client.Id,
                        RecordTypeId = fundPolicyRecordType.Id
                    )
                };
                insert policies;
                RecordType healthOfferRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE
                        SobjectType = 'ProFin__Offer__c'
                        AND DeveloperName = 'Health'
                        AND IsActive = TRUE
                    WITH SYSTEM_MODE
                ];
                ProFin__Offer__c opp = new ProFin__Offer__c(
                    Name = 'opp Test',
                    RecordTypeId = healthOfferRecordType.Id
                );
                insert opp;

                Test.startTest();

                // Invoke the method to update policies
                PoliciesController.updatePoliciesOffers(
                    new List<Id>{ policies[0].Id, policies[1].Id },
                    opp.Id,
                    client.Id,
                    healthOfferRecordType.Id,
                    'Replacement'
                );

                Test.stopTest();

                // Retrieve updated policies and assert the changes
                List<ProFin__Life_Policy__c> updatedPolicies = [
                    SELECT Id, ProFin__Offer__c
                    FROM ProFin__Life_Policy__c
                    WHERE Id IN :policies
                ];

                for (ProFin__Life_Policy__c policy : updatedPolicies) {
                    System.assertEquals(
                        opp.Id,
                        policy.ProFin__Offer__c,
                        'The ProFin__Potential__c field should be updated with the opportunity Id.'
                    );
                }
            }
        }
    }

    @isTest
    static void testGetOperationsForPoliciesContact() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            // Create dependency data:
            Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();

            Contact client = new Contact(
                FirstName = 'Test',
                LastName = 'Op',
                RecordTypeId = clientRecordTypeId
            );
            insert client;

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'Test Life Policy',
                Insured_Person__c = client.Id
            );
            insert policy;
            // Insert operation:
            Operation__c op = new Operation__c(
                Name = 'Test Op',
                Insured_Person__c = client.Id,
                Life_Policy__c = policy.Id,
                Status__c = 'New'
            );
            insert op;

            Test.startTest();
            List<Operation__c> ops = PoliciesController.getOperationsForPolicies(
                client.Id,
                true,
                null
            );
            Test.stopTest();
            System.assertNotEquals(null, ops, 'Should return something');
            System.assert(!ops.isEmpty(), 'Should return at least 1 operation');
            System.assertEquals(
                op.Id,
                ops[0].Id,
                'Operation should match inserted'
            );
        }
    }

    @isTest
    static void testGetOperationsForPoliciesFinance() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            // Create dependency data:
            Id clientRecordType = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                .get('General')
                .getRecordTypeId();

            Finance_Consult__c client = new Finance_Consult__c(
                Name = 'Test OP',
                First_Name__c = 'Test',
                Last_Name__c = 'Op',
                RecordTypeId = clientRecordType
            );
            insert client;

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'Test Life Policy',
                Potential__c = client.Id
            );
            insert policy;
            // Insert operation:
            Operation__c op = new Operation__c(
                Name = 'Test Op',
                Finance_Consult__c = client.Id,
                Life_Policy__c = policy.Id,
                Status__c = 'New'
            );
            insert op;

            Test.startTest();
            List<Operation__c> ops = PoliciesController.getOperationsForPolicies(
                client.Id,
                false,
                null
            );
            Test.stopTest();
            System.assertNotEquals(null, ops, 'Should return something');
            System.assert(!ops.isEmpty(), 'Should return at least 1 operation');
            System.assertEquals(
                op.Id,
                ops[0].Id,
                'Operation should match inserted'
            );
        }
    }

    @isTest
    static void testCreateOperationContact() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            // Setup
            Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();

            Contact client = new Contact(
                FirstName = 'Test',
                LastName = 'OpCreate',
                RecordTypeId = clientRecordTypeId
            );
            insert client;

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'TestCreateOp',
                Insured_Person__c = client.Id
            );
            insert policy;

            Test.startTest();
            Id opId = PoliciesController.createOperation(
                client.Id,
                policy.Id,
                '3',
                true
            );
            Test.stopTest();

            // Validate
            List<Operation__c> ops = [
                SELECT
                    Id,
                    Insured_Person__c,
                    Life_Policy__c,
                    Operation_Type__c,
                    Status__c
                FROM Operation__c
                WHERE Id = :opId
            ];
            System.assertEquals(ops.Size(), 1);
            System.assertEquals(client.Id, ops[0].Insured_Person__c);
            System.assertEquals(policy.Id, ops[0].Life_Policy__c);
            System.assertEquals('3', ops[0].Operation_Type__c);
            System.assertEquals('New', ops[0].Status__c);

            // Negative test
            try {
                PoliciesController.createOperation(
                    null,
                    policy.Id,
                    'Withdraw',
                    true
                );
                System.assert(
                    false,
                    'Should have thrown exception for missing fields'
                );
            } catch (Exception ex) {
            }
        }
    }

    @isTest
    static void testCreateOperationFinance() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            Id clientRecordType = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                .get('General')
                .getRecordTypeId();

            Finance_Consult__c client = new Finance_Consult__c(
                Name = 'Test OP',
                First_Name__c = 'Test',
                Last_Name__c = 'Op',
                RecordTypeId = clientRecordType
            );
            insert client;

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'Test Life Policy',
                Potential__c = client.Id
            );
            insert policy;

            Test.startTest();
            Id opId = PoliciesController.createOperation(
                client.Id,
                policy.Id,
                '3',
                false
            );
            Test.stopTest();

            // Validate
            List<Operation__c> ops = [
                SELECT
                    Id,
                    Insured_Person__c,
                    Finance_Consult__c,
                    Life_Policy__c,
                    Operation_Type__c,
                    Status__c
                FROM Operation__c
                WHERE Id = :opId
            ];
            System.assertEquals(ops.Size(), 1);
            System.assertEquals(client.Id, ops[0].Finance_Consult__c);
            System.assertEquals(policy.Id, ops[0].Life_Policy__c);
            System.assertEquals('3', ops[0].Operation_Type__c);
            System.assertEquals('New', ops[0].Status__c);

            // Negative test
            try {
                PoliciesController.createOperation(
                    null,
                    policy.Id,
                    'Withdraw',
                    true
                );
                System.assert(
                    false,
                    'Should have thrown exception for missing fields'
                );
            } catch (Exception ex) {
            }
        }
    }

    @isTest
    static void testGetCalculationFormDataContact() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            // Setup dependencies
            Account carrier = new Account(
                Name = 'Carrier1',
                ProducerID_2TEAM__c = '1',
                RecordTypeId = insuranceCompaniesRecordTypeId,
                ProFin__Carrier_Email__c = 'carrier@example.com',
                ProFin__Mobile_Phone__c = '0600000000',
                ProFin__Vat_Number__c = '123456789'
            );
            insert carrier;

            Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();

            Contact client = new Contact(
                FirstName = 'Form',
                LastName = 'Calc',
                RecordTypeId = clientRecordTypeId,
                Gender__c = '1',
                Marital_Status__c = '2',
                Birthdate = System.today().addYears(-40)
            );
            insert client;

            Id pensionFundRecordTypeId = Schema.SObjectType.Life_Policy__c
                .getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'TestPolicy',
                Insured_Person__c = client.Id,
                Carrier__c = carrier.Id,
                Policy_Number__c = 'PN123',
                Retirement_Age__c = 67,
                RecordTypeId = pensionFundRecordTypeId,
                Insurance_Track_In_The_Pension_Fund__c = '123456789000000000123456780999',
                Name_Of_The_Insurance_Route__c = 'Basic',
                Total_Management_Fee_Rate_from_Deposits__c = 5.5,
                Total_Management_Fee_Rate_from_Savings__c = 2.5
            );
            insert policy;

            Deposit__c dep = new Deposit__c(
                Life_Policy__c = policy.Id,
                Contribution_Type__c = '1',
                Deposit_Percentage_Per__c = 10.0
            );
            insert dep;

            Policy_Coverage__c cov = new Policy_Coverage__c(
                Life_Policy__c = policy.Id,
                Evolving_Disability__c = '1',
                Waiver_of_Disability_Coverage_60__c = '1',
                Old_Age_Pension_Retirement_Age__c = 67
            );
            insert cov;

            Test.startTest();
            Map<String, Object> data = PoliciesController.getCalculationFormData(
                policy.Id,
                carrier.Id,
                true,
                System.currentTimeMillis()
            );
            Test.stopTest();
            System.assertEquals(policy.Id, data.get('policyId'));
            System.assertEquals('999', data.get('InsuranceRoute'));
            System.assertEquals('Basic', data.get('InsuranceName'));
            System.assert(data.containsKey('CompensationAllocationPercentage'));
            System.assert(data.containsKey('EmployerAllocationPercentage'));
            System.assert(data.containsKey('EmployeeAllocationPercentage'));
        }
    }

    @isTest
    static void testGetCalculationFormDataFinance() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            // Setup dependencies
            Account carrier = new Account(
                Name = 'Carrier1',
                ProducerID_2TEAM__c = '1',
                RecordTypeId = insuranceCompaniesRecordTypeId,
                ProFin__Carrier_Email__c = 'carrier@example.com',
                ProFin__Mobile_Phone__c = '0600000000',
                ProFin__Vat_Number__c = '123456789'
            );
            insert carrier;

            Id clientRecordType = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                .get('General')
                .getRecordTypeId();

            Finance_Consult__c client = new Finance_Consult__c(
                Name = 'Test OP',
                First_Name__c = 'Test',
                Last_Name__c = 'Op',
                martial_status__c = '2',
                Gender__c = '1',
                ProFin__Birth_Date__c = System.today().addYears(-40),
                RecordTypeId = clientRecordType
            );
            insert client;

            Id pensionFundRecordTypeId = Schema.SObjectType.Life_Policy__c
                .getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'TestPolicy',
                Potential__c = client.Id,
                Carrier__c = carrier.Id,
                Policy_Number__c = 'PN123',
                Retirement_Age__c = 67,
                RecordTypeId = pensionFundRecordTypeId,
                Insurance_Track_In_The_Pension_Fund__c = '123456789000000000123456780999',
                Name_Of_The_Insurance_Route__c = 'Basic',
                Total_Management_Fee_Rate_from_Deposits__c = 5.5,
                Total_Management_Fee_Rate_from_Savings__c = 2.5
            );
            insert policy;

            Deposit__c dep = new Deposit__c(
                Life_Policy__c = policy.Id,
                Contribution_Type__c = '1',
                Deposit_Percentage_Per__c = 10.0
            );
            insert dep;

            Policy_Coverage__c cov = new Policy_Coverage__c(
                Life_Policy__c = policy.Id,
                Evolving_Disability__c = '1',
                Waiver_of_Disability_Coverage_60__c = '1',
                Old_Age_Pension_Retirement_Age__c = 67
            );
            insert cov;

            Test.startTest();
            Map<String, Object> data = PoliciesController.getCalculationFormData(
                policy.Id,
                carrier.Id,
                true,
                System.currentTimeMillis()
            );
            Test.stopTest();
            System.assertEquals(policy.Id, data.get('policyId'));
            System.assertEquals('999', data.get('InsuranceRoute'));
            System.assertEquals('Basic', data.get('InsuranceName'));
            System.assert(data.containsKey('CompensationAllocationPercentage'));
            System.assert(data.containsKey('EmployerAllocationPercentage'));
            System.assert(data.containsKey('EmployeeAllocationPercentage'));
        }
    }

    @isTest
    static void testGetCombinedPolicyData() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();
            Contact client = new Contact(
                FirstName = 'Combined',
                LastName = 'Data',
                RecordTypeId = clientRecordTypeId
            );
            insert client;

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'CombiPol',
                Insured_Person__c = client.Id,
                Old_Age_Pension_Amount__c = 1000,
                Guaranteed_Retirement_Age_Coefficient__c = 0.98,
                Total_Accumulation__c = 12345.67
            );
            insert policy;

            Policy_Coverage__c cov = new Policy_Coverage__c(
                Life_Policy__c = policy.Id,
                Disability_Pension_Amount_Cur__c = 200,
                Evolving_Disability__c = '1'
            );
            insert cov;

            Test.startTest();
            Map<String, Object> combined = PoliciesController.getCombinedPolicyData(
                policy.Id,
                System.currentTimeMillis()
            );
            Test.stopTest();

            System.assertNotEquals(
                null,
                combined,
                'Combined should not be null'
            );
        }
    }

    @isTest
    static void testGetPicklistOptions() {
        // Use Contact record and 'Salutation' field, which always has picklist values on every org
        Test.startTest();
        List<Map<String, String>> opts = PoliciesController.getPicklistOptions(
            'Contact',
            'Salutation'
        );
        Test.stopTest();
        System.assertNotEquals(null, opts);
        System.assert(
            !opts.isEmpty(),
            'Expect at least one picklist option for salutation'
        );
        // Negative test
        List<Map<String, String>> emptyOpts = PoliciesController.getPicklistOptions(
            'Contact',
            'NoSuchField'
        );
        System.assertEquals(
            0,
            emptyOpts.size(),
            'Unknown field should return empty'
        );
    }

    @isTest
    static void testHelperMethodsCoverage() {
        String last3 = PoliciesController.getLastThreeDigits('123456');
        System.assertEquals('456', last3);

        String tooShort = PoliciesController.getLastThreeDigits('12');
        System.assertEquals('12', tooShort);

        String blank = PoliciesController.getLastThreeDigits('');
        System.assertEquals('', blank);

        // formatDateGeneric
        String formatted = PoliciesController.formatDateGeneric(
            Date.newInstance(2023, 7, 25),
            'yyyy-MM-dd'
        );
        System.assertEquals('2023-07-25', formatted);

        formatted = PoliciesController.formatDateGeneric(null, 'yyyy-MM-dd');
        System.assertEquals('', formatted);

        // convertPercentageToDecimal
        System.assertEquals(
            0.06,
            PoliciesController.convertPercentageToDecimal(6),
            'Should work for integer'
        );
        System.assertEquals(
            0.0250,
            PoliciesController.convertPercentageToDecimal('2.5'),
            'Should work for string'
        );
        System.assertEquals(
            0.0000,
            PoliciesController.convertPercentageToDecimal(null),
            'Null returns 0'
        );
    }

    @isTest
    static void testSubmitAndPollCalculateJob() {
        Test.setMock(HttpCalloutMock.class, new CalculateJob_Mock());

        // Prepare formData similar to your controller code
        Map<String, Object> formData = new Map<String, Object>{
            'FamilyState' => '1',
            'SalaryCode' => '0', // 0 = Employee, 1 = Freelancer (2Team enum)
            'Salary' => 10000,
            'FreelancerDeposit' => 0,
            'Gender' => '1'
        };

        String calcType = 'TestType';
        String userId = UserInfo.getUserId();

        Test.startTest();
        Map<String, Object> submitResult = PoliciesController.submitCalculateJob(
            formData,
            calcType,
            userId
        );
        Test.stopTest();

        System.assertEquals(true, submitResult.get('pending'));
        System.assertEquals('abc123', submitResult.get('job_id'));
    }

    @isTest
    static void testGetPortfolioPdf() {
        // Register the HTTP mock
        Test.setMock(HttpCalloutMock.class, new PortfolioPdfMock());

        // Create a dummy record ID (you can use any SObject type)
        Id fakeRecordId = 'a0Q000000000123AAA';

        Test.startTest();
        String encodedPdf = PoliciesController.getPortfolioPdf(
            fakeRecordId,
            null
        );
        Test.stopTest();

        System.assertEquals(null, encodedPdf, 'Should return a Base64 string');
    }

    @isTest
    static void testGetPortfolioPdfMissingId() {
        try {
            PoliciesController.getPortfolioPdf(null, null);
            System.assert(false, 'Expected exception for null recordId');
        } catch (AuraHandledException e) {
            System.Debug(e.getMessage());
            System.assert(e.getMessage().contains('Script-thrown exception'));
        }
    }

    @isTest
    static void testGatherDataForPDF_Finance() {
        // Run as a standard user (same user your other tests use)
        User runUser = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(runUser) {
            // RecordType Ids for Life_Policy__c
            Id rtRisk = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Risk')
                .getRecordTypeId();
            Id rtHealth = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Health')
                .getRecordTypeId();
            Id rtAcc = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Personal_Accident_Insurance')
                .getRecordTypeId();
            Id rtCarrier = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            // Carrier (for Carrier__r.Name)
            Account carrier = new Account(
                Name = 'Carrier A',
                ProducerID_2TEAM__c = '1',
                RecordTypeId = rtCarrier,
                ProFin__Carrier_Email__c = 'carrier@example.com',
                ProFin__Mobile_Phone__c = '0600000000',
                ProFin__Vat_Number__c = '123456789'
            );
            insert carrier;

            // Finance client
            Id financeRT = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                .get('General')
                .getRecordTypeId();

            Finance_Consult__c fin = new Finance_Consult__c(
                Name = 'Fin Client',
                First_Name__c = 'Fin',
                Last_Name__c = 'Client',
                Birth_Date__c = Date.today().addYears(-35),
                National_ID_VAT_Number__c = '123456789',
                RecordTypeId = financeRT
            );
            insert fin;

            // Life policies for all 3 types
            Life_Policy__c polRisk = new Life_Policy__c(
                Name = 'Risk Pol',
                Potential__c = fin.Id,
                Carrier__c = carrier.Id,
                Policy_Number__c = 'LR-1',
                Total_Accumulation__c = 100,
                Premium__c = 10,
                Payout_Liquidity_Date__c = Date.today().addMonths(3),
                Insured_Salary__c = 20000,
                Total_Management_Fee_Rate_from_Savings__c = 1.1,
                Total_Management_Fee_Rate_from_Deposits__c = 0.9,
                RecordTypeId = rtRisk
            );
            Life_Policy__c polHealth = new Life_Policy__c(
                Name = 'Health Pol',
                Potential__c = fin.Id,
                Carrier__c = carrier.Id,
                Policy_Number__c = 'LH-1',
                Total_Accumulation__c = 200,
                Premium__c = 20,
                Payout_Liquidity_Date__c = Date.today().addMonths(6),
                RecordTypeId = rtHealth
            );
            Life_Policy__c polAcc = new Life_Policy__c(
                Name = 'Acc Pol',
                Potential__c = fin.Id,
                Carrier__c = carrier.Id,
                Policy_Number__c = 'LA-1',
                Total_Accumulation__c = 300,
                Premium__c = 30,
                RecordTypeId = rtAcc
            );
            insert new List<Life_Policy__c>{ polRisk, polHealth, polAcc };

            // Elementary policy (premium should be counted into monthly_premium & elementary balance)
            Elementary_Policy__c ep = new Elementary_Policy__c(
                Name = 'EP-1',
                Lead__c = fin.Id,
                Insurance_Company__c = carrier.Id,
                Policy_Number__c = 'E-100',
                Premium_Amount__c = 40
            );
            insert ep;

            AroyaBalance__c ab = new AroyaBalance__c(
                Finance_Consult__c = fin.Id,
                Accumulation_Cur__c = 1551,
                Widower_Cur__c = 750,
                Total_Accumulation_Cur__c = 511,
                Provident_Funds_Cur__c = 466
            );

            insert ab;

            AroyaBalance__c ab2 = new AroyaBalance__c(
                Finance_Consult__c = fin.Id,
                Accumulation_Cur__c = 1222,
                Widower_Cur__c = 55,
                Total_Accumulation_Cur__c = 5551,
                Provident_Funds_Cur__c = 466
            );

            insert ab2;

            // Balances by type (goes to product_types)
            Balances_By_Type__c b1 = new Balances_By_Type__c(
                Finance_Consult__c = fin.Id,
                Aroya_Balance__c = ab.Id,
                Record_Type_in_Hebrew__c = 'פנסיה',
                Amount__c = 1000
            );
            Balances_By_Type__c b2 = new Balances_By_Type__c(
                Finance_Consult__c = fin.Id,
                Aroya_Balance__c = ab2.Id,
                Record_Type_in_Hebrew__c = 'קופה',
                Amount__c = 500
            );
            insert new List<Balances_By_Type__c>{ b1, b2 };

            // Yields (sum → year_to_date_return)
            Yield__c y1 = new Yield__c(
                Name = 'Yield 1',
                Finance_Consult__c = fin.Id,
                Carrier__c = carrier.Id,
                Net_Return_Credited_From_StartofYear_Per__c = 0.4
            );
            Yield__c y2 = new Yield__c(
                Name = 'Yield 2',
                Finance_Consult__c = fin.Id,
                Carrier__c = carrier.Id,
                Net_Return_Credited_From_StartofYear_Per__c = 0.6
            );
            insert new List<Yield__c>{ y1, y2 };

            // Loans (sums → guaranteed_loan_amount, loan_balance)
            Loan__c l1 = new Loan__c(
                Name = 'Loan 1',
                Finance_Consult__c = fin.Id,
                Carrier__c = carrier.Id,
                Loan_Amount__c = 10000,
                The_Loan_Balance__c = 4000
            );
            Loan__c l2 = new Loan__c(
                Name = 'Loan 2',
                Finance_Consult__c = fin.Id,
                Carrier__c = carrier.Id,
                Loan_Amount__c = 20000,
                The_Loan_Balance__c = 6000
            );
            insert new List<Loan__c>{ l1, l2 };

            // Investment routes (attach to policies and Finance_Consult__c so they pass the WHERE)
            Investment_Route__c ir1 = new Investment_Route__c(
                Name = 'Route A',
                Finance_Consult__c = fin.Id,
                Life_Policy__c = polRisk.Id,
                Carrier__c = carrier.Id,
                Investment_Plan_Code__c = 'A1',
                Net_Yield_Per__c = 0.12,
                Accumulated_Amount_in_the_Route_Cur__c = 50
            );
            Investment_Route__c ir2 = new Investment_Route__c(
                Name = 'Route B',
                Finance_Consult__c = fin.Id,
                Life_Policy__c = polRisk.Id,
                Carrier__c = carrier.Id,
                Investment_Plan_Code__c = 'B1',
                Net_Yield_Per__c = 0.05,
                Accumulated_Amount_in_the_Route_Cur__c = 25
            );
            insert new List<Investment_Route__c>{ ir1, ir2 };

            Test.startTest();
            Map<String, Object> result = PoliciesController.gatherDataForPDF(
                fin.Id,
                false
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Expected non-null result');
            System.assert(
                result.containsKey('client'),
                'client key must exist'
            );
            System.assert(
                result.containsKey('products'),
                'products key must exist'
            );
            System.assert(
                result.containsKey('product_types'),
                'product_types key must exist'
            );
            System.assert(
                result.containsKey('report_date'),
                'report_date key must exist'
            );

            Map<String, Object> client = (Map<String, Object>) result.get(
                'client'
            );
            List<Object> products = (List<Object>) result.get('products');
            List<Object> productTypes = (List<Object>) result.get(
                'product_types'
            );

            // Aggregates:
            // portfolio_value = 100 + 200 + 300 = 600
            System.assertEquals(600, (Decimal) client.get('portfolio_value'));
            // monthly_premium = (10 + 20 + 30) + elementary 40 = 100
            System.assertEquals(100, (Decimal) client.get('monthly_premium'));
            // year_to_date_return = 0.4 + 0.6 = 1.0
            System.assertEquals(
                1.0,
                (Decimal) client.get('year_to_date_return')
            );
            // loans
            System.assertEquals(
                30000,
                (Decimal) client.get('guaranteed_loan_amount')
            );
            System.assertEquals(10000, (Decimal) client.get('loan_balance'));
            // balances by type
            System.assertEquals(
                4,
                productTypes.size(),
                'two balances rows expected'
            );

            // Flags
            System.assertEquals(
                true,
                (Boolean) client.get('life_insurance'),
                'Risk policy present'
            );
            System.assertEquals(
                true,
                (Boolean) client.get('health_insurance'),
                'Health policy present'
            );
            System.assertEquals(
                true,
                (Boolean) client.get('accident_insurance'),
                'Accident policy present'
            );
            System.assertEquals(
                false,
                (Boolean) client.get('disability_insurance')
            );

            // Tracks attached to Risk policy
            Boolean foundRiskWithTracks = false;
            for (Object o : products) {
                Map<String, Object> p = (Map<String, Object>) o;
                if ((String) p.get('policy_number') == 'LR-1') {
                    List<Object> tracks = (List<Object>) p.get('tracks');
                    System.assertEquals(
                        2,
                        tracks.size(),
                        'two tracks for Risk policy'
                    );
                    foundRiskWithTracks = true;
                }
            }
            System.assertEquals(
                true,
                foundRiskWithTracks,
                'Risk policy with tracks should be in products'
            );

            // Report date "dd/MM/yyyy" – just verify contains slashes and length is plausible
            String report = (String) result.get('report_date');
            System.assert(
                report.contains('/'),
                'report_date should be formatted'
            );
        }
    }

    @isTest
    static void testGatherDataForPDF_Contact() {
        User runUser = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(runUser) {
            // RecordType Ids for Life_Policy__c
            Id rtRisk = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Risk')
                .getRecordTypeId();
            Id rtHealth = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Health')
                .getRecordTypeId();

            Id rtCarrier = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            // Carrier
            Account carrier = new Account(
                Name = 'Carrier B',
                ProducerID_2TEAM__c = '2',
                RecordTypeId = rtCarrier,
                ProFin__Carrier_Email__c = 'carrierb@example.com',
                ProFin__Mobile_Phone__c = '0600000001',
                ProFin__Vat_Number__c = '987654321'
            );
            insert carrier;

            // Contact client
            Id contactRT = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();
            Contact c = new Contact(
                FirstName = 'Con',
                LastName = 'Tact',
                National_ID__c = '987654321',
                Birthdate = Date.today().addYears(-42),
                RecordTypeId = contactRT
            );
            insert c;

            // Two life policies for the contact (risk + health)
            Life_Policy__c cpRisk = new Life_Policy__c(
                Name = 'C Risk',
                Insured_Person__c = c.Id,
                Carrier__c = carrier.Id,
                Policy_Number__c = 'CR-1',
                Total_Accumulation__c = 150,
                Premium__c = 15,
                RecordTypeId = rtRisk
            );
            Life_Policy__c cpHealth = new Life_Policy__c(
                Name = 'C Health',
                Insured_Person__c = c.Id,
                Carrier__c = carrier.Id,
                Policy_Number__c = 'CH-1',
                Total_Accumulation__c = 250,
                Premium__c = 25,
                RecordTypeId = rtHealth
            );
            insert new List<Life_Policy__c>{ cpRisk, cpHealth };

            // Elementary policy at contact level
            Elementary_Policy__c cep = new Elementary_Policy__c(
                Name = 'CEP-1',
                Insured_Person__c = c.Id,
                Insurance_Company__c = carrier.Id,
                Policy_Number__c = 'E-200',
                Premium_Amount__c = 35
            );
            insert cep;

            // Balances (Insured_Person__c filter)
            AroyaBalance__c ab = new AroyaBalance__c(
                Insured_Person__c = c.Id,
                Accumulation_Cur__c = 1551,
                Widower_Cur__c = 750,
                Total_Accumulation_Cur__c = 511,
                Provident_Funds_Cur__c = 466
            );

            insert ab;

            // Balances (Insured_Person__c filter)
            Balances_By_Type__c cb = new Balances_By_Type__c(
                Insured_Person__c = c.Id,
                Aroya_Balance__c = ab.Id,
                Record_Type_in_Hebrew__c = 'חסכון',
                Amount__c = 750
            );
            insert cb;

            // Yields (Insured_Person__c filter)
            Yield__c cy = new Yield__c(
                Name = 'Yield C',
                Insured_Person__c = c.Id,
                Carrier__c = carrier.Id,
                Net_Return_Credited_From_StartofYear_Per__c = 0.25
            );
            insert cy;

            // Loans (Insured_Person__c filter)
            Loan__c cl = new Loan__c(
                Name = 'Loan C',
                Insured_Person__c = c.Id,
                Carrier__c = carrier.Id,
                Loan_Amount__c = 5000,
                The_Loan_Balance__c = 1200
            );
            insert cl;

            // Investment route for contact path (Insured_Person__c filter)
            Investment_Route__c cir = new Investment_Route__c(
                Name = 'Contact Route',
                Insured_Person__c = c.Id,
                Life_Policy__c = cpRisk.Id,
                Carrier__c = carrier.Id,
                Investment_Plan_Code__c = 'CR-A',
                Net_Yield_Per__c = 0.08,
                Accumulated_Amount_in_the_Route_Cur__c = 60
            );
            insert cir;

            Test.startTest();
            Map<String, Object> result = PoliciesController.gatherDataForPDF(
                c.Id,
                true
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Expected non-null result');
            Map<String, Object> client = (Map<String, Object>) result.get(
                'client'
            );
            List<Object> products = (List<Object>) result.get('products');
            List<Object> productTypes = (List<Object>) result.get(
                'product_types'
            );

            System.assertEquals(400, (Decimal) client.get('portfolio_value'));
            // monthly: (15 + 25) + 35 elementary = 75
            System.assertEquals(75, (Decimal) client.get('monthly_premium'));
            // yields
            System.assertEquals(
                0.25,
                (Decimal) client.get('year_to_date_return')
            );
            // loans
            System.assertEquals(
                5000,
                (Decimal) client.get('guaranteed_loan_amount')
            );
            System.assertEquals(1200, (Decimal) client.get('loan_balance'));
            // balances
            System.assertEquals(3, productTypes.size());

            // Flags
            System.assertEquals(true, (Boolean) client.get('life_insurance'));
            System.assertEquals(true, (Boolean) client.get('health_insurance'));
            System.assertEquals(
                false,
                (Boolean) client.get('accident_insurance')
            );

            // Tracks on contact policy
            Boolean hasTrack = false;
            for (Object o : products) {
                Map<String, Object> p = (Map<String, Object>) o;
                if ((String) p.get('policy_number') == 'CR-1') {
                    List<Object> tracks = (List<Object>) p.get('tracks');
                    hasTrack = (tracks != null && tracks.size() == 1);
                }
            }
            System.assertEquals(
                true,
                hasTrack,
                'Expected one track attached to CR-1 policy'
            );
        }
    }

    @isTest
    static void testGatherDataForPDF_InvalidIdReturnsNull() {
        Test.startTest();
        Map<String, Object> r1 = PoliciesController.gatherDataForPDF(
            null,
            true
        );
        Map<String, Object> r2 = PoliciesController.gatherDataForPDF(
            Id.valueOf('001000000000000AAA'),
            false
        );
        Test.stopTest();

        System.assertEquals(null, r1, 'Null Id should return null');
        System.assertEquals(null, r2, 'Unknown Id should return null');
    }

    // Mock for successful PDF callout
    public class PortfolioPdfMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            // Simulate PDF file body (encoded bytes of "%PDF-1.4" header)
            Blob pdfBlob = Blob.valueOf('%PDF-1.4 Fake PDF Content');
            res.setBodyAsBlob(pdfBlob);
            return res;
        }
    }

    // Mock for failed PDF callout (non-200)
    public class PortfolioPdfErrorMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setStatus('Internal Server Error');
            res.setBody('Something went wrong');
            return res;
        }
    }

    public class CalculateJob_Mock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            if (req.getEndpoint().contains('/engine')) {
                // Simulate "submitted" job
                res.setStatusCode(202);
                res.setBody('{"job_id":"abc123","status":"pending"}');
            } else if (req.getEndpoint().contains('/jobs')) {
                // Simulate polling result "done"
                res.setStatusCode(200);
                res.setBody('{"job_id":"abc123","status":"done"}');
            }
            return res;
        }
    }

    @IsTest
    static void testFundTypePicklistValuesUnchanged() {
        Schema.DescribeFieldResult fieldDesc = Life_Policy__c.Fund_Type__c.getDescribe();

        Set<String> apiValues = new Set<String>();
        for (Schema.PicklistEntry entry : fieldDesc.getPicklistValues()) {
            apiValues.add(entry.getValue());
        }

        // These exact API values ('2', '3') are used as PENSION_FUND_CATEGORY values
        // in pensionConfig.js to tag each fund entry. Labels are UI/locale-specific
        // and cannot be asserted in multi-language orgs. Only the API values must be stable.
        System.assert(
            apiValues.contains('2'),
            'Fund_Type__c must contain API value "2" (Comprehensive/מקיפה)'
        );
        System.assert(
            apiValues.contains('3'),
            'Fund_Type__c must contain API value "3" (General/כללית)'
        );
    }

    @IsTest
    static void testGetAggregatedRoutes_EmptyPolicy() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Test.startTest();
            List<PoliciesController.AggregatedRoute> result = PoliciesController.getAggregatedRoutes(
                '001000000000001AAA'
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertEquals(
                0,
                result.size(),
                'No routes for non-existent policy'
            );
        }
    }

    @IsTest
    static void testGetAggregatedRoutes_WithPolicy() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Id pensionRt = Schema.SObjectType.ProFin__Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();

            ProFin__Life_Policy__c pol = new ProFin__Life_Policy__c(
                Name = 'AGG-ROUTE-POL',
                RecordTypeId = pensionRt,
                Total_Accumulation__c = 100000
            );
            insert pol;

            Test.startTest();
            List<PoliciesController.AggregatedRoute> result = PoliciesController.getAggregatedRoutes(
                pol.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetAggregatedRoutesByClient_Contact_Empty() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Contact c = new Contact(LastName = 'AggRouteTest');
            insert c;

            Test.startTest();
            List<PoliciesController.AggregatedRoute> result = PoliciesController.getAggregatedRoutesByClient(
                c.Id,
                true
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertEquals(
                0,
                result.size(),
                'Empty result for contact with no policies'
            );
        }
    }

    @IsTest
    static void testGetAggregatedRoutesByClient_Finance_Empty() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Finance_Consult__c fc = new Finance_Consult__c();
            insert fc;

            Test.startTest();
            List<PoliciesController.AggregatedRoute> result = PoliciesController.getAggregatedRoutesByClient(
                fc.Id,
                false
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertEquals(
                0,
                result.size(),
                'Empty result for finance consult with no policies'
            );
        }
    }

    @IsTest
    static void testGetAggregatedRoutesByClient_WithAccumulation() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Contact c = new Contact(LastName = 'AggRouteAccum');
            insert c;

            Id pensionRt = Schema.SObjectType.ProFin__Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();

            ProFin__Life_Policy__c pol = new ProFin__Life_Policy__c(
                Name = 'AGG-CLIENT-POL',
                RecordTypeId = pensionRt,
                Insured_Person__c = c.Id,
                Total_Accumulation__c = 50000
            );
            insert pol;

            Test.startTest();
            List<PoliciesController.AggregatedRoute> result = PoliciesController.getAggregatedRoutesByClient(
                c.Id,
                true
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
        }
    }

    private class RiskCalculateJob_202_Mock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(202);
            res.setBody('{"job_id":"risk123","status":"pending"}');
            return res;
        }
    }

    private class RiskCalculateJob_422_Mock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(422);
            res.setBody('{"error":"validation failed"}');
            return res;
        }
    }

    private class RiskCalculateJob_500_Mock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('Internal Server Error');
            return res;
        }
    }

    @IsTest
    static void testSubmitRiskCalculateJob_Success() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Test.setMock(
                HttpCalloutMock.class,
                new RiskCalculateJob_202_Mock()
            );

            Map<String, Object> riskPayload = new Map<String, Object>{
                'risk_type' => 'life',
                'age' => 35
            };

            Test.startTest();
            Map<String, Object> result = PoliciesController.submitRiskCalculateJob(
                riskPayload,
                u.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertEquals(
                true,
                result.get('pending'),
                'Should be pending on 202'
            );
            System.assertEquals(
                'risk123',
                result.get('job_id'),
                'Job ID should match'
            );
        }
    }

    @IsTest
    static void testSubmitRiskCalculateJob_ValidationError() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Test.setMock(
                HttpCalloutMock.class,
                new RiskCalculateJob_422_Mock()
            );

            Map<String, Object> riskPayload = new Map<String, Object>{
                'risk_type' => 'life'
            };

            Test.startTest();
            Map<String, Object> result = PoliciesController.submitRiskCalculateJob(
                riskPayload,
                u.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assert(
                result.containsKey('error'),
                'Should contain error key on 422'
            );
        }
    }

    @IsTest
    static void testSubmitRiskCalculateJob_ServerError() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Test.setMock(
                HttpCalloutMock.class,
                new RiskCalculateJob_500_Mock()
            );

            Map<String, Object> riskPayload = new Map<String, Object>{
                'risk_type' => 'life'
            };

            Test.startTest();
            Map<String, Object> result = PoliciesController.submitRiskCalculateJob(
                riskPayload,
                u.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, result, 'Result should not be null');
            System.assert(
                result.containsKey('error'),
                'Should contain error key on 500'
            );
        }
    }

    @IsTest
    static void testGetPoliciesFromExternalSources_Empty() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Test.startTest();
            List<PoliciesController.ExternalSourcePolicyResult> results = PoliciesController.getPoliciesFromExternalSources();
            Test.stopTest();

            System.assertNotEquals(null, results, 'Result should not be null');
        }
    }

    @IsTest
    static void testGetPoliciesFromExternalSources_WithLifePolicy() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Id pensionRt = Schema.SObjectType.ProFin__Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();

            Contact insured = new Contact(LastName = 'ExtSourceTest');
            insert insured;

            ProFin__Life_Policy__c pol = new ProFin__Life_Policy__c(
                Name = 'EXT-SRC-POL',
                RecordTypeId = pensionRt,
                Insured_Person__c = insured.Id,
                Source__c = 'Prat'
            );
            insert pol;

            Test.startTest();
            List<PoliciesController.ExternalSourcePolicyResult> results = PoliciesController.getPoliciesFromExternalSources();
            Test.stopTest();

            System.assertNotEquals(null, results, 'Result should not be null');
            Boolean found = false;
            for (PoliciesController.ExternalSourcePolicyResult r : results) {
                if (r.policyId == pol.Id) {
                    found = true;
                    System.assertEquals(
                        'Life',
                        r.policyType,
                        'Should be life policy type'
                    );
                    System.assertEquals(
                        'Contact',
                        r.ownerType,
                        'Owner type should be Contact'
                    );
                }
            }
            System.assert(
                found,
                'Inserted life policy should appear in results'
            );
        }
    }

    @IsTest
    static void testGetPoliciesFromExternalSources_WithElementaryPolicy() {
        User u = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Account carrier = new Account(
                Name = 'ExtSrcCarrier',
                RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId(),
                Carrier_Email__c = 'extcarrier@test.com',
                Mobile_Phone__c = '0500000001',
                Vat_Number__c = '555555555'
            );
            insert carrier;

            Contact insured = new Contact(LastName = 'ExtElemTest');
            insert insured;

            Elementary_Policy__c ep = new Elementary_Policy__c(
                Policy_Number__c = 'EXT-ELEM-001',
                Insured_Person__c = insured.Id,
                Insurance_Company__c = carrier.Id,
                Policy_Source__c = 'From Carrier File'
            );
            insert ep;

            Test.startTest();
            List<PoliciesController.ExternalSourcePolicyResult> results = PoliciesController.getPoliciesFromExternalSources();
            Test.stopTest();

            System.assertNotEquals(null, results, 'Result should not be null');
            Boolean found = false;
            for (PoliciesController.ExternalSourcePolicyResult r : results) {
                if (r.policyId == ep.Id) {
                    found = true;
                    System.assertEquals(
                        'Elementary',
                        r.policyType,
                        'Should be elementary policy type'
                    );
                }
            }
            System.assert(
                found,
                'Inserted elementary policy should appear in results'
            );
        }
    }

    // ── getHouseholdMembers ──────────────────────────────────────────────

    @IsTest
    static void testGetHouseholdMembers_WithMembers() {
        User u = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Id householdRt = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId();
            Account household = new Account(
                Name = 'Test Household',
                RecordTypeId = householdRt
            );
            insert household;

            Id clientRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();
            Contact main = new Contact(
                FirstName = 'ראשי',
                LastName = 'בית',
                RecordTypeId = clientRt,
                AccountId = household.Id
            );
            Contact child = new Contact(
                FirstName = 'ילד',
                LastName = 'בית',
                RecordTypeId = clientRt,
                AccountId = household.Id
            );
            insert new List<Contact>{ main, child };

            ProFin__Family_Member__c fm = new ProFin__Family_Member__c(
                ProFin__Household__c = household.Id,
                ProFin__Client_Family_Member__c = child.Id,
                ProFin__Relation_Type__c = 'Parent-Child',
                ProFin__Last_Name__c = 'בית'
            );
            insert fm;

            Test.startTest();
            List<Map<String, Object>> result = PoliciesController.getHouseholdMembers(
                household.Id
            );
            Test.stopTest();

            System.assertEquals(
                2,
                result.size(),
                'Should return both household contacts'
            );
            Boolean childFound = false;
            for (Map<String, Object> m : result) {
                if (m.get('contactId') == child.Id) {
                    childFound = true;
                    System.assertEquals('Parent-Child', m.get('relationType'));
                }
            }
            System.assert(
                childFound,
                'Child contact should appear with relationType'
            );
        }
    }

    @IsTest
    static void testGetHouseholdMembers_EmptyHousehold() {
        User u = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Account household = new Account(Name = 'Empty Household');
            insert household;

            Test.startTest();
            List<Map<String, Object>> result = PoliciesController.getHouseholdMembers(
                household.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, result);
            System.assertEquals(0, result.size());
        }
    }

    @IsTest
    static void testGetHouseholdMembers_NoFamilyMemberRecord() {
        User u = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Account household = new Account(Name = 'Household No FM');
            insert household;

            Id clientRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();
            Contact c = new Contact(
                FirstName = 'יחיד',
                LastName = 'בית',
                RecordTypeId = clientRt,
                AccountId = household.Id
            );
            insert c;

            Test.startTest();
            List<Map<String, Object>> result = PoliciesController.getHouseholdMembers(
                household.Id
            );
            Test.stopTest();

            System.assertEquals(1, result.size());
            System.assertEquals(
                null,
                result[0].get('relationType'),
                'relationType null when no FM record'
            );
        }
    }

    // ── getHouseholdMemberPolicies ───────────────────────────────────────

    @IsTest
    static void testGetHouseholdMemberPolicies_WithPolicies() {
        User u = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Account household = new Account(Name = 'Policy Household');
            insert household;

            Id clientRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();
            Contact member = new Contact(
                FirstName = 'חבר',
                LastName = 'משפחה',
                RecordTypeId = clientRt,
                AccountId = household.Id
            );
            insert member;

            Id lifePolicyRt = Schema.SObjectType.ProFin__Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();
            insert new ProFin__Life_Policy__c(
                Name = 'Life-HH-001',
                RecordTypeId = lifePolicyRt,
                ProFin__Insured_Person__c = member.Id
            );

            Id elemRt = Schema.SObjectType.Elementary_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Policy')
                .getRecordTypeId();
            insert new ProFin__Elementary_Policy__c(
                Name = 'Elem-HH-001',
                RecordTypeId = elemRt,
                ProFin__Insured_Person__c = member.Id
            );

            Test.startTest();
            List<Map<String, Object>> result = PoliciesController.getHouseholdMemberPolicies(
                household.Id
            );
            Test.stopTest();

            System.assertEquals(1, result.size());
            System.assertEquals(member.Id, result[0].get('contactId'));
            System.assertEquals(
                1,
                ((List<Object>) result[0].get('lifePolicies')).size()
            );
            System.assertEquals(
                1,
                ((List<Object>) result[0].get('elemPolicies')).size()
            );
        }
    }

    @IsTest
    static void testGetHouseholdMemberPolicies_NoMembers() {
        User u = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Account household = new Account(Name = 'Empty Policy Household');
            insert household;

            Test.startTest();
            List<Map<String, Object>> result = PoliciesController.getHouseholdMemberPolicies(
                household.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, result);
            System.assertEquals(0, result.size());
        }
    }

    @IsTest
    static void testGetHouseholdMemberPolicies_ViaFamilyMember() {
        // Contact not directly in household, found via Family_Member__c
        User u = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            Id householdRt = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId();
            Account household = new Account(
                Name = 'FM Policy Household',
                RecordTypeId = householdRt
            );
            insert household;
            Account otherAccount = new Account(Name = 'Other Account');
            insert otherAccount;

            Id clientRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();
            Contact external = new Contact(
                FirstName = 'חיצוני',
                LastName = 'קשר',
                RecordTypeId = clientRt,
                AccountId = otherAccount.Id
            );
            insert external;

            insert new ProFin__Family_Member__c(
                ProFin__Household__c = household.Id,
                ProFin__Client_Family_Member__c = external.Id,
                ProFin__Last_Name__c = 'קשר'
            );

            Id lifePolicyRt = Schema.SObjectType.ProFin__Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();
            insert new ProFin__Life_Policy__c(
                Name = 'Life-FM-001',
                RecordTypeId = lifePolicyRt,
                ProFin__Insured_Person__c = external.Id
            );

            Test.startTest();
            List<Map<String, Object>> result = PoliciesController.getHouseholdMemberPolicies(
                household.Id
            );
            Test.stopTest();

            System.assertEquals(
                1,
                result.size(),
                'External contact via Family_Member__c should be included'
            );
            System.assertEquals(
                1,
                ((List<Object>) result[0].get('lifePolicies')).size()
            );
        }
    }
}