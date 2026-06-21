@isTest
private class LifeFileUploadControllerTest {
    @TestSetup
    static void setup() {
        Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        Account agency = new Account(
            Name = 'Test Agency',
            RecordTypeId = agencyRtId,
            Mobile_Phone__c = '0501112233'
        );
        insert agency;
    }

    @isTest
    static void test_getAgencies_returns_agency_accounts() {
        List<Map<String, String>> result = LifeFileUploadController.getAgencies();

        System.assert(result.size() > 0, 'Should return at least one agency');
        System.assertNotEquals(null, result[0].get('value'));
        System.assertNotEquals(null, result[0].get('label'));
    }

    @isTest
    static void test_getActiveUsers_returns_users() {
        List<Map<String, String>> result = LifeFileUploadController.getActiveUsers();

        System.assert(
            result.size() > 0,
            'Should return at least one active user'
        );
        System.assertNotEquals(null, result[0].get('value'));
        System.assertNotEquals(null, result[0].get('label'));
    }

    @isTest
    static void test_uploadFile_delegates_to_handler() {
        // Run as a user with the Productive_Finance perm set so the FLS-gated
        // SOQL inside FileUploadHandlerProdukzia (WITH USER_MODE) can read
        // Account.Vat_Number__c. Without this the query fails with the
        // misleading "No such column 'Vat_Number__c'" error.
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User runner = users[0];

        System.runAs(runner) {
            Account acc = new Account(Name = 'Test Account');
            insert acc;

            ContentVersion cv = new ContentVersion(
                Title = 'Life Test File',
                VersionData = Blob.valueOf('Life data'),
                PathOnClient = 'LifeTestFile.txt',
                FirstPublishLocationId = acc.Id
            );
            insert cv;

            ContentVersion inserted = [
                SELECT Id, ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ];

            Test.setMock(HttpCalloutMock.class, new MockOkResponse());

            Test.startTest();
            LifeFileUploadController.uploadFile(
                new List<String>{ inserted.ContentDocumentId },
                '514123456',
                'כלל חיים',
                null,
                null,
                null
            );
            Test.stopTest();

            // Life branch composes "פרודוקציה חיים - <verbatim carrier label>".
            Load_Identifier__c lid = [
                SELECT Name, File_Name__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals(
                'פרודוקציה חיים - כלל חיים',
                lid.Name,
                'Life LID name should be composed from branch + verbatim label'
            );
            System.assertEquals(
                'Life Test File',
                lid.File_Name__c,
                'File_Name__c must keep the raw file title'
            );
        }
    }

    @isTest
    static void test_uploadFile_with_all_optional_params() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User runner = users[0];

        System.runAs(runner) {
            Account acc = new Account(Name = 'Test Account 2');
            insert acc;

            ContentVersion cv = new ContentVersion(
                Title = 'Life Test File 2',
                VersionData = Blob.valueOf('data'),
                PathOnClient = 'file2.txt',
                FirstPublishLocationId = acc.Id
            );
            insert cv;

            ContentVersion inserted = [
                SELECT Id, ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ];

            Test.setMock(HttpCalloutMock.class, new MockOkResponse());

            Test.startTest();
            LifeFileUploadController.uploadFile(
                new List<String>{ inserted.ContentDocumentId },
                '514123456',
                'מגדל',
                runner.Id,
                null,
                runner.Id
            );
            Test.stopTest();

            System.assert(
                true,
                'uploadFile should complete with optional params'
            );
        }
    }

    @isTest
    static void test_uploadFile_rejects_RB_only_for_harel() {
        // Harel VAT + filename starting with "RB" → covers-only upload that
        // would silently fail in the Lambda. Validation must reject it
        // before any Load_Identifier is created.
        Account acc = new Account(Name = 'Harel RB Test');
        insert acc;

        ContentVersion cv = new ContentVersion(
            Title = 'RB0851602',
            VersionData = Blob.valueOf('covers data'),
            PathOnClient = 'RB0851602.zip',
            FirstPublishLocationId = acc.Id
        );
        insert cv;

        Id cdId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ]
        .ContentDocumentId;

        Test.startTest();
        Boolean threw = false;
        try {
            LifeFileUploadController.uploadFile(
                new List<String>{ cdId },
                '520004078', // Harel
                'הראל',
                null,
                null,
                null
            );
        } catch (AuraHandledException e) {
            threw = true;
        }
        Test.stopTest();

        System.assert(threw, 'Should reject Harel RB-only upload');
    }

    @isTest
    static void test_uploadFile_rejects_SB_only_for_hachshara() {
        Account acc = new Account(Name = 'Hachshara SB Test');
        insert acc;

        ContentVersion cv = new ContentVersion(
            Title = 'SB123456',
            VersionData = Blob.valueOf('covers data'),
            PathOnClient = 'SB123456.zip',
            FirstPublishLocationId = acc.Id
        );
        insert cv;

        Id cdId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ]
        .ContentDocumentId;

        Test.startTest();
        Boolean threw = false;
        try {
            LifeFileUploadController.uploadFile(
                new List<String>{ cdId },
                '520042177', // Hachshara
                'הכשרה',
                null,
                null,
                null
            );
        } catch (AuraHandledException e) {
            threw = true;
        }
        Test.stopTest();

        System.assert(threw, 'Should reject Hachshara SB-only upload');
    }

    @isTest
    static void test_validation_passes_for_RP_filename() {
        // RP starts with "RP" — clients+policies file, allowed.
        Account acc = new Account(Name = 'Harel RP Test');
        insert acc;

        ContentVersion cv = new ContentVersion(
            Title = 'RP0851602',
            VersionData = Blob.valueOf('clients data'),
            PathOnClient = 'RP0851602.zip',
            FirstPublishLocationId = acc.Id
        );
        insert cv;

        Id cdId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ]
        .ContentDocumentId;

        Test.startTest();
        // Should not throw — RP is the clients/policies file, valid on its own.
        LifeFileUploadController.validateNotCoversOnly(
            new List<String>{ cdId },
            '520004078'
        );
        Test.stopTest();
    }

    @isTest
    static void test_validation_passes_for_non_harel_carriers() {
        // Same RB-prefix filename but a different carrier — not gated.
        Account acc = new Account(Name = 'Other Carrier Test');
        insert acc;

        ContentVersion cv = new ContentVersion(
            Title = 'RB0851602',
            VersionData = Blob.valueOf('data'),
            PathOnClient = 'RB0851602.zip',
            FirstPublishLocationId = acc.Id
        );
        insert cv;

        Id cdId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ]
        .ContentDocumentId;

        Test.startTest();
        LifeFileUploadController.validateNotCoversOnly(
            new List<String>{ cdId },
            '520023185' // Phoenix
        );
        Test.stopTest();
    }

    private class MockOkResponse implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status":"ok"}');
            res.setStatusCode(200);
            return res;
        }
    }
}