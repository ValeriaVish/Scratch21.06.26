/**
 * @description Test class for FlowFileUploadController
 */
@isTest
private class FlowFileUploadControllerTest {
    /**
     * Helper method to create test Offer record
     */
    private static Offer__c createTestOffer(Id insuranceCompanyId) {
        Offer__c offer = new Offer__c(
            ProFin__Insurance_Company__c = insuranceCompanyId
        );
        insert offer;
        return offer;
    }

    /**
     * Setup test data - creates Insurance Company Account needed for Life_Application__c
     */
    @testSetup
    static void setupTestData() {
        Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        Account insuranceCompany = new Account(
            Name = 'Test Insurance Company',
            RecordTypeId = insuranceCompaniesRecordTypeId,
            ProFin__Carrier_Email__c = 'carrier@example.com',
            ProFin__Mobile_Phone__c = '0600000000',
            ProFin__Vat_Number__c = '123456789'
        );
        insert insuranceCompany;
    }

    /**
     * Helper method to create a test ContentVersion and return its ContentDocumentId
     */
    private static String createTestFile(String fileName) {
        ContentVersion cv = new ContentVersion();
        cv.Title = fileName;
        cv.PathOnClient = fileName;
        cv.VersionData = Blob.valueOf('Test file content');
        cv.ContentLocation = 'S';
        insert cv;

        ContentVersion insertedCV = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];
        return insertedCV.ContentDocumentId;
    }

    @isTest
    static void testMoveNewFilesToTarget_OnlyNewFiles() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];

        // Arrange - Create Offer and Application
        Offer__c offer = createTestOffer(insuranceCompany.Id);
        Life_Application__c application = new Life_Application__c(
            Name = 'Test Application',
            ProFin__Insurance_Company__c = insuranceCompany.Id
        );
        insert application;

        // Create and link OLD file (before flow starts)
        String oldFileId = createTestFile('old_file.pdf');
        insert new ContentDocumentLink(
            ContentDocumentId = oldFileId,
            LinkedEntityId = offer.Id,
            ShareType = 'V'
        );

        // Small delay to ensure timestamp difference
        Long startTime = System.now().getTime();
        while (System.now().getTime() - startTime < 1000) {
            // Wait 1 second
        }

        // Capture flow start time (after old file, before new files)
        Datetime flowStartTime = Datetime.now();

        // Small delay to ensure new files have later timestamp
        startTime = System.now().getTime();
        while (System.now().getTime() - startTime < 1000) {
            // Wait 1 second
        }

        // Create and link NEW files (after flow starts)
        String newFile1Id = createTestFile('new_file1.pdf');
        String newFile2Id = createTestFile('new_file2.pdf');
        insert new List<ContentDocumentLink>{
            new ContentDocumentLink(
                ContentDocumentId = newFile1Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            ),
            new ContentDocumentLink(
                ContentDocumentId = newFile2Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            )
        };

        // Prepare request
        FlowFileUploadController.MoveFilesRequest request = new FlowFileUploadController.MoveFilesRequest();
        request.sourceRecordId = offer.Id;
        request.targetRecordId = application.Id;
        request.flowStartTime = flowStartTime;

        // Act
        Test.startTest();
        FlowFileUploadController.moveNewFilesToTarget(
            new List<FlowFileUploadController.MoveFilesRequest>{ request }
        );
        Test.stopTest();

        // Assert - Only new files moved to Application
        List<ContentDocumentLink> applicationLinks = [
            SELECT ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :application.Id
        ];
        System.assertEquals(
            2,
            applicationLinks.size(),
            'Should have 2 new files on Application'
        );

        // Assert - Old file still on Offer, new files removed from Offer
        List<ContentDocumentLink> offerLinks = [
            SELECT ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :offer.Id
        ];
        System.assertEquals(
            1,
            offerLinks.size(),
            'Should have 1 old file remaining on Offer'
        );
        System.assertEquals(
            oldFileId,
            offerLinks[0].ContentDocumentId,
            'Old file should remain on Offer'
        );
    }

    @isTest
    static void testMoveNewFilesToTarget_NoNewFiles() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];

        // Arrange - Create Offer with old files only
        Offer__c offer = createTestOffer(insuranceCompany.Id);

        String oldFileId = createTestFile('old_file.pdf');
        insert new ContentDocumentLink(
            ContentDocumentId = oldFileId,
            LinkedEntityId = offer.Id,
            ShareType = 'V'
        );

        Life_Application__c application = new Life_Application__c(
            Name = 'Test Application',
            ProFin__Insurance_Company__c = insuranceCompany.Id
        );
        insert application;

        // Capture flow start time AFTER files were uploaded (add 1 second to ensure clear boundary)
        Datetime flowStartTime = Datetime.now().addSeconds(1);

        FlowFileUploadController.MoveFilesRequest request = new FlowFileUploadController.MoveFilesRequest();
        request.sourceRecordId = offer.Id;
        request.targetRecordId = application.Id;
        request.flowStartTime = flowStartTime;

        // Act
        Test.startTest();
        FlowFileUploadController.moveNewFilesToTarget(
            new List<FlowFileUploadController.MoveFilesRequest>{ request }
        );
        Test.stopTest();

        // Assert - No files moved
        List<ContentDocumentLink> applicationLinks = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :application.Id
        ];
        System.assertEquals(
            0,
            applicationLinks.size(),
            'Should have no files on Application'
        );

        // Assert - Old file still on Offer
        List<ContentDocumentLink> offerLinks = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :offer.Id
        ];
        System.assertEquals(
            1,
            offerLinks.size(),
            'Old file should remain on Offer'
        );
    }

    @isTest
    static void testMoveNewFilesToTarget_AllNewFiles() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];

        // Arrange
        Offer__c offer = createTestOffer(insuranceCompany.Id);

        // Capture flow start time BEFORE uploading files
        Datetime flowStartTime = Datetime.now().addSeconds(-1);

        // Upload files after flow starts
        String file1Id = createTestFile('file1.pdf');
        String file2Id = createTestFile('file2.pdf');
        insert new List<ContentDocumentLink>{
            new ContentDocumentLink(
                ContentDocumentId = file1Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            ),
            new ContentDocumentLink(
                ContentDocumentId = file2Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            )
        };

        Life_Application__c application = new Life_Application__c(
            Name = 'Test Application',
            ProFin__Insurance_Company__c = insuranceCompany.Id
        );
        insert application;

        FlowFileUploadController.MoveFilesRequest request = new FlowFileUploadController.MoveFilesRequest();
        request.sourceRecordId = offer.Id;
        request.targetRecordId = application.Id;
        request.flowStartTime = flowStartTime;

        // Act
        Test.startTest();
        FlowFileUploadController.moveNewFilesToTarget(
            new List<FlowFileUploadController.MoveFilesRequest>{ request }
        );
        Test.stopTest();

        // Assert - All files moved
        List<ContentDocumentLink> applicationLinks = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :application.Id
        ];
        System.assertEquals(
            2,
            applicationLinks.size(),
            'Should have 2 files on Application'
        );

        List<ContentDocumentLink> offerLinks = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :offer.Id
        ];
        System.assertEquals(
            0,
            offerLinks.size(),
            'Should have no files on Offer'
        );
    }

    @isTest
    static void testGetFilesForRecord_WithFiles() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];
        Offer__c offer = createTestOffer(insuranceCompany.Id);

        // Create files
        String file1Id = createTestFile('file1.pdf');
        String file2Id = createTestFile('file2.png');

        insert new List<ContentDocumentLink>{
            new ContentDocumentLink(
                ContentDocumentId = file1Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            ),
            new ContentDocumentLink(
                ContentDocumentId = file2Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            )
        };

        Test.startTest();
        List<FlowFileUploadController.FileInfo> files = FlowFileUploadController.getFilesForRecord(
            offer.Id,
            null
        );
        Test.stopTest();

        System.assertEquals(2, files.size(), 'Should return 2 files');
        Set<Id> returnedIds = new Set<Id>();
        for (FlowFileUploadController.FileInfo info : files) {
            returnedIds.add(info.contentDocumentId);
        }
        System.assert(returnedIds.contains(file1Id), 'Should contain file1');
        System.assert(returnedIds.contains(file2Id), 'Should contain file2');
    }

    @isTest
    static void testGetFilesForRecord_NoFiles() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];
        Offer__c offer = createTestOffer(insuranceCompany.Id);

        Test.startTest();
        List<FlowFileUploadController.FileInfo> files = FlowFileUploadController.getFilesForRecord(
            offer.Id,
            null
        );
        Test.stopTest();

        System.assertEquals(0, files.size(), 'Should return empty list');
    }

    @isTest
    static void testGetFilesForRecord_WithTimeFilter() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];
        Offer__c offer = createTestOffer(insuranceCompany.Id);

        // Create old file
        String oldFileId = createTestFile('old_file.pdf');
        insert new ContentDocumentLink(
            ContentDocumentId = oldFileId,
            LinkedEntityId = offer.Id,
            ShareType = 'V'
        );

        // Wait 1 second
        Long startTime = System.now().getTime();
        while (System.now().getTime() - startTime < 1000) {
        }

        // Capture flow start time
        Datetime flowStartTime = Datetime.now();

        // Wait 1 second
        startTime = System.now().getTime();
        while (System.now().getTime() - startTime < 1000) {
        }

        // Create new files
        String newFile1Id = createTestFile('new_file1.pdf');
        String newFile2Id = createTestFile('new_file2.pdf');
        insert new List<ContentDocumentLink>{
            new ContentDocumentLink(
                ContentDocumentId = newFile1Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            ),
            new ContentDocumentLink(
                ContentDocumentId = newFile2Id,
                LinkedEntityId = offer.Id,
                ShareType = 'V'
            )
        };

        Test.startTest();
        List<FlowFileUploadController.FileInfo> files = FlowFileUploadController.getFilesForRecord(
            offer.Id,
            flowStartTime
        );
        Test.stopTest();

        System.assertEquals(2, files.size(), 'Should return only 2 new files');
        Set<Id> returnedIds = new Set<Id>();
        for (FlowFileUploadController.FileInfo info : files) {
            returnedIds.add(info.contentDocumentId);
        }
        System.assert(
            returnedIds.contains(newFile1Id),
            'Should contain newFile1'
        );
        System.assert(
            returnedIds.contains(newFile2Id),
            'Should contain newFile2'
        );
        System.assert(
            !returnedIds.contains(oldFileId),
            'Should NOT contain oldFile'
        );
    }

    @isTest
    static void testDeleteFile_Success() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];
        Offer__c offer = createTestOffer(insuranceCompany.Id);
        String fileId = createTestFile('todelete.pdf');

        insert new ContentDocumentLink(
            ContentDocumentId = fileId,
            LinkedEntityId = offer.Id,
            ShareType = 'V'
        );

        Test.startTest();
        FlowFileUploadController.deleteFile(fileId);
        Test.stopTest();

        // Verify ContentDocument is deleted
        List<ContentDocument> docs = [
            SELECT Id
            FROM ContentDocument
            WHERE Id = :fileId
        ];
        System.assertEquals(
            0,
            docs.size(),
            'ContentDocument should be deleted'
        );
    }

    @isTest
    static void testDeleteFile_VerifyCascade() {
        // Get Insurance Company from test setup
        Account insuranceCompany = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];
        Offer__c offer = createTestOffer(insuranceCompany.Id);
        String fileId = createTestFile('cascade.pdf');

        insert new ContentDocumentLink(
            ContentDocumentId = fileId,
            LinkedEntityId = offer.Id,
            ShareType = 'V'
        );

        Test.startTest();
        FlowFileUploadController.deleteFile(fileId);
        Test.stopTest();

        // Verify ContentDocumentLink is also deleted
        List<ContentDocumentLink> links = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE ContentDocumentId = :fileId AND LinkedEntityId = :offer.Id
        ];
        System.assertEquals(
            0,
            links.size(),
            'ContentDocumentLink should be cascade deleted'
        );
    }
}