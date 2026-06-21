@isTest
private class ElementaryFileUploadControllerTest {
    @isTest
    static void test_uploadFile_composes_elementary_lid_name() {
        // Run as a user with the Productive_Finance perm set so the FLS-gated
        // SOQL inside FileUploadHandlerProdukzia (WITH USER_MODE) can read
        // Account.Vat_Number__c.
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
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
            Account acc = new Account(Name = 'Test Account');
            insert acc;

            ContentVersion cv = new ContentVersion(
                Title = 'Elementary Test File',
                VersionData = Blob.valueOf('elementary data'),
                PathOnClient = 'ElementaryTestFile.txt',
                FirstPublishLocationId = acc.Id
            );
            insert cv;

            Id cdId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ]
            .ContentDocumentId;

            Test.setMock(HttpCalloutMock.class, new MockOkResponse());

            Test.startTest();
            ElementaryFileUploadController.uploadFile(
                new List<String>{ cdId },
                '513741017', // איילון
                'איילון',
                null,
                null,
                null
            );
            Test.stopTest();

            Load_Identifier__c lid = [
                SELECT Name, File_Name__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals(
                'פרודוקציה אלמנטרי - איילון',
                lid.Name,
                'Elementary LID name should be branch + verbatim label'
            );
            System.assertEquals(
                'Elementary Test File',
                lid.File_Name__c,
                'File_Name__c must keep the raw file title'
            );
        }
    }

    @isTest
    static void test_uploadFile_falls_back_to_filename_when_no_carrier_name() {
        // Non-UI caller (Workbench/Postman) with no carrier label → the
        // defensive fallback keeps the raw file title as the LID name.
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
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
            Account acc = new Account(Name = 'Test Account 2');
            insert acc;

            ContentVersion cv = new ContentVersion(
                Title = 'NoCarrierName.txt',
                VersionData = Blob.valueOf('data'),
                PathOnClient = 'NoCarrierName.txt',
                FirstPublishLocationId = acc.Id
            );
            insert cv;

            Id cdId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ]
            .ContentDocumentId;

            Test.setMock(HttpCalloutMock.class, new MockOkResponse());

            Test.startTest();
            ElementaryFileUploadController.uploadFile(
                new List<String>{ cdId },
                '513741017',
                '', // no carrier label
                null,
                null,
                null
            );
            Test.stopTest();

            Load_Identifier__c lid = [
                SELECT Name
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals(
                'NoCarrierName.txt',
                lid.Name,
                'Blank carrier label should fall back to the raw file title'
            );
        }
    }

    @isTest
    static void test_selected_carrier_resolves_via_vat_alias() {
        // The LWC dropdown sends איילון as 520030677 but the org Account
        // carries 513741017 — the alias map must bridge the two so
        // Selected_Carrier__c is populated.
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }

        // Carrier creation is restricted to System Administrators by a
        // validation rule; a nested runAs also breaks the mixed-DML chain
        // with the perm-set assignment above.
        Account carrier = new Account(
            Name = 'איילון חברה לביטוח',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId(),
            Vat_Number__c = '513741017',
            Carrier_Email__c = 'ayalon@test.example'
        );
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert carrier;
        }

        System.runAs(users[0]) {
            Account acc = new Account(Name = 'Test Account Alias');
            insert acc;
            ContentVersion cv = new ContentVersion(
                Title = 'AliasVat.txt',
                VersionData = Blob.valueOf('data'),
                PathOnClient = 'AliasVat.txt',
                FirstPublishLocationId = acc.Id
            );
            insert cv;
            Id cdId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ]
            .ContentDocumentId;

            Test.setMock(HttpCalloutMock.class, new MockOkResponse());

            Test.startTest();
            ElementaryFileUploadController.uploadFile(
                new List<String>{ cdId },
                '520030677', // LWC's איילון VAT — differs from the Account's
                'איילון',
                null,
                null,
                null
            );
            Test.stopTest();

            Load_Identifier__c lid = [
                SELECT Selected_Carrier__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals(
                carrier.Id,
                lid.Selected_Carrier__c,
                'Alias VAT must resolve the carrier the user picked'
            );
        }
    }

    @isTest
    static void test_selected_carrier_falls_back_to_dropdown_label() {
        // Carrier Account exists but was created without a VAT — the verbatim
        // dropdown label must still resolve it by name.
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }

        // Account VAT differs from the LWC dropdown's VAT and no alias maps
        // between them — only the verbatim dropdown label can resolve it.
        Account carrier = new Account(
            Name = 'שומרה חברה לביטוח',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId(),
            Vat_Number__c = '520017450',
            Carrier_Email__c = 'shomera@test.example'
        );
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert carrier;
        }

        System.runAs(users[0]) {
            Account acc = new Account(Name = 'Test Account Label');
            insert acc;
            ContentVersion cv = new ContentVersion(
                Title = 'LabelFallback.txt',
                VersionData = Blob.valueOf('data'),
                PathOnClient = 'LabelFallback.txt',
                FirstPublishLocationId = acc.Id
            );
            insert cv;
            Id cdId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ]
            .ContentDocumentId;

            Test.setMock(HttpCalloutMock.class, new MockOkResponse());

            Test.startTest();
            ElementaryFileUploadController.uploadFile(
                new List<String>{ cdId },
                '510015951', // שומרה VAT — no Account carries it
                'שומרה',
                null,
                null,
                null
            );
            Test.stopTest();

            Load_Identifier__c lid = [
                SELECT Selected_Carrier__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals(
                carrier.Id,
                lid.Selected_Carrier__c,
                'Dropdown label must resolve the carrier when the VAT does not match any Account'
            );
        }
    }

    @isTest
    static void test_selected_carrier_stays_null_when_carrier_missing() {
        // No matching carrier Account in the org (the Mishmeret שלמה case) —
        // the upload must still create the LID, with Selected_Carrier__c null.
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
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
            Account acc = new Account(Name = 'Test Account Missing');
            insert acc;
            ContentVersion cv = new ContentVersion(
                Title = 'MissingCarrier.txt',
                VersionData = Blob.valueOf('data'),
                PathOnClient = 'MissingCarrier.txt',
                FirstPublishLocationId = acc.Id
            );
            insert cv;
            Id cdId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ]
            .ContentDocumentId;

            Test.setMock(HttpCalloutMock.class, new MockOkResponse());

            Test.startTest();
            ElementaryFileUploadController.uploadFile(
                new List<String>{ cdId },
                '513879189', // שלמה — no such carrier Account in this org
                'שלמה',
                null,
                null,
                null
            );
            Test.stopTest();

            Load_Identifier__c lid = [
                SELECT Selected_Carrier__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals(
                null,
                lid.Selected_Carrier__c,
                'Unresolvable carrier must not block the upload; LID is created with a null selection'
            );
        }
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