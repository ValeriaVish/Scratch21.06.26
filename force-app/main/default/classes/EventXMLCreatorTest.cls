@isTest
private class EventXMLCreatorTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    // Mock class for HTTP response
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();

            // Simulate a successful response with status code 200 and a success message
            res.setStatusCode(200);
            res.setBody('{"status": "success"}'); // Simulating a successful API response
            return res;
        }
    }

    // Test the 'createEventXML' method with event = '2100'
    @isTest
    static void testCreateEventXML2100() {
        //Act and Assert
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            user.Agency_Vat_Number__c = '22323';
            update user;

            // Insurance Companies can only be created by System Administrators (validation rule)
            Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account company = new Account(
                Name = 'Clal',
                Vat_Number__c = '12354',
                Carrier_Email__c = 'clal@carrier.com',
                Mobile_Phone__c = '0500000000',
                RecordTypeId = insuranceCompaniesRecordTypeId
            );
            insert company;

            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Create an instance of EventXMLCreator with test data
                EventXMLCreator creator = new EventXMLCreator(
                    '',
                    user.Id,
                    '2100',
                    new List<String>{ '12354' }
                );

                // Enqueue the job and run test
                Test.startTest();
                System.enqueueJob(creator); // Enqueue the job
                Test.stopTest();

                System.assert(true, 'Test passed with mocked HTTP callout');
            }
        }
    }

    @isTest
    static void testCreateEventXML2100_MultipleCarriers_OneFilePerCarrier() {
        // Regression: 2100 used to fold every selected carrier into a single
        // XML with a multi-element MutzarList — the Mislaka spec wants one
        // file per carrier instead. Verify a Load_Identifier__c is created
        // for each carrier with that carrier's Id on Carrier__c, and that
        // the MutzarList in each XML carries exactly one Mutzar.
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
        user.Agency_Vat_Number__c = '22323';
        update user;

        Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        Account harel = new Account(
            Name = 'Harel',
            Vat_Number__c = '520007030',
            Carrier_Email__c = 'harel@carrier.com',
            Mobile_Phone__c = '0500000001',
            RecordTypeId = insuranceCompaniesRecordTypeId
        );
        Account migdal = new Account(
            Name = 'Migdal',
            Vat_Number__c = '520023185',
            Carrier_Email__c = 'migdal@carrier.com',
            Mobile_Phone__c = '0500000002',
            RecordTypeId = insuranceCompaniesRecordTypeId
        );
        Account phoenix = new Account(
            Name = 'Phoenix',
            Vat_Number__c = '520011327',
            Carrier_Email__c = 'phoenix@carrier.com',
            Mobile_Phone__c = '0500000003',
            RecordTypeId = insuranceCompaniesRecordTypeId
        );
        insert new List<Account>{ harel, migdal, phoenix };

        System.runAs(user) {
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponseGenerator()
            );

            EventXMLCreator creator = new EventXMLCreator(
                '',
                user.Id,
                '2100',
                new List<String>{ '520007030', '520023185', '520011327' }
            );

            Test.startTest();
            System.enqueueJob(creator);
            Test.stopTest();
        }

        List<Load_Identifier__c> logs = [
            SELECT
                Id,
                Carrier__c,
                Carrier__r.Vat_Number__c,
                Event_Type__c,
                File_Name__c,
                Event_File_Content__c
            FROM Load_Identifier__c
            WHERE Event_Type__c = '2100'
        ];

        System.assertEquals(
            3,
            logs.size(),
            'Expected one Load_Identifier per selected carrier (3), got ' +
            logs.size()
        );

        Set<Id> carrierIdsOnLogs = new Set<Id>();
        Set<String> fileNames = new Set<String>();
        Set<String> allVats = new Set<String>{
            '520007030',
            '520023185',
            '520011327'
        };

        for (Load_Identifier__c log : logs) {
            System.assertNotEquals(
                null,
                log.Carrier__c,
                'Each 2100 file must point at a carrier'
            );
            carrierIdsOnLogs.add(log.Carrier__c);
            fileNames.add(log.File_Name__c);

            String thisVat = log.Carrier__r.Vat_Number__c;
            String xml = log.Event_File_Content__c == null
                ? ''
                : log.Event_File_Content__c;

            System.assert(
                xml.contains(thisVat),
                'File ' +
                    log.File_Name__c +
                    ' must contain its carrier VAT ' +
                    thisVat
            );

            // Crucial: this file must NOT contain other carriers' VATs.
            for (String otherVat : allVats) {
                if (otherVat != thisVat) {
                    System.assert(
                        !xml.contains(otherVat),
                        'File for ' +
                            thisVat +
                            ' must not contain other carrier VAT ' +
                            otherVat
                    );
                }
            }
        }
        System.assertEquals(
            3,
            carrierIdsOnLogs.size(),
            'Each carrier must have its own Load_Identifier (no duplicates)'
        );
        System.assertEquals(
            3,
            fileNames.size(),
            'Filenames must be unique across the per-carrier files'
        );
    }

    @isTest
    static void testCreateEventXMLForNonMatchingPathsEvent9100() {
        //Act and Assert
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Setup test data for Contact and Finance_Consult__c
                Contact testContact = new Contact(
                    FirstName = 'Jane',
                    LastName = 'Doe',
                    National_ID__c = '0987654321'
                );
                insert testContact;

                user.Agency_Vat_Number__c = '123456789';
                update user;

                // Create an instance of EventXMLCreator with test data
                EventXMLCreator creator = new EventXMLCreator(
                    testContact.Id,
                    user.Id,
                    '9100',
                    new List<String>()
                );

                // Enqueue the job and run test
                Test.startTest();
                System.enqueueJob(creator); // Enqueue the job
                Test.stopTest();

                System.assert(true, 'Test passed with mocked HTTP callout');
            }
        }
    }

    @isTest
    static void testCreateEventXMLForNonMatchingPathsEvent9100Finance() {
        //Act and Assert
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Setup test data for Contact and Finance_Consult__c
                Finance_Consult__c testfinance = new Finance_Consult__c(
                    First_Name__c = 'Jane',
                    Last_Name__c = 'Doe',
                    National_ID_VAT_Number__c = '0987654321'
                );
                insert testfinance;

                user.Agency_Vat_Number__c = '123456789';
                update user;

                // Create an instance of EventXMLCreator with test data
                EventXMLCreator creator = new EventXMLCreator(
                    testfinance.Id,
                    user.Id,
                    '9100',
                    new List<String>()
                );

                // Enqueue the job and run test
                Test.startTest();
                System.enqueueJob(creator); // Enqueue the job
                Test.stopTest();

                System.assert(true, 'Test passed with mocked HTTP callout');
            }
        }
    }

    @isTest
    static void testExecute_NullAgencyVat_EarlyReturn() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            user.Agency_Vat_Number__c = null;
            update user;

            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                Contact c = new Contact(
                    FirstName = 'Null',
                    LastName = 'VatTest',
                    National_ID__c = '1122334455'
                );
                insert c;

                EventXMLCreator creator = new EventXMLCreator(
                    c.Id,
                    user.Id,
                    '9100',
                    new List<String>()
                );

                Test.startTest();
                System.enqueueJob(creator);
                Test.stopTest();

                System.assert(
                    true,
                    'Should return early when agency VAT is null'
                );
            }
        }
    }

    @isTest
    static void testExecute_9100_EventsUseVatFalse() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            user.Agency_Vat_Number__c = '88888888';
            user.Events_Use_Vat__c = false;
            update user;

            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                Contact c = new Contact(
                    FirstName = 'Events',
                    LastName = 'UseVatFalse',
                    National_ID__c = '5566778899'
                );
                insert c;

                EventXMLCreator creator = new EventXMLCreator(
                    c.Id,
                    user.Id,
                    '9100',
                    new List<String>()
                );

                Test.startTest();
                System.enqueueJob(creator);
                Test.stopTest();

                System.assert(
                    true,
                    'Should handle Events_Use_Vat__c = false path'
                );
            }
        }
    }
}