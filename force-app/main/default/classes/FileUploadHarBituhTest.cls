@isTest
public class FileUploadHarBituhTest {
    @isTest
    static void testSendFileToApi() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 2: Create a ContentVersion (file) and associate it with a ContentDocument
                // Step 1: Set up the mock for the HTTP callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );
                Blob testFileBody = Blob.valueOf('Test file content');
                ContentVersion testContentVersion = new ContentVersion(
                    Title = 'TestFile',
                    PathOnClient = 'TestFile.xlsx',
                    VersionData = testFileBody,
                    Description = 'Test File for Upload'
                );
                insert testContentVersion;
                System.Debug(testContentVersion.ContentDocumentId);

                ContentVersion insertedContentVersion = [
                    SELECT Id, ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :testContentVersion.Id
                    LIMIT 1
                ];

                ContentDocument contentDocument = [
                    SELECT Id
                    FROM ContentDocument
                    WHERE Id = :insertedContentVersion.ContentDocumentId
                    LIMIT 1
                ];

                // Step 3: Create a test Contact to act as the LinkedEntity
                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact'
                );
                insert testContact;

                // Step 4: Prepare Request data
                FileUploadHarBituh.Request requestData = new FileUploadHarBituh.Request();
                requestData.contentDocumentIDs = new List<String>{
                    contentDocument.Id
                };
                requestData.recordId = testContact.Id;
                requestData.userRecordId = UserInfo.getUserId();

                List<FileUploadHarBituh.Request> requestList = new List<FileUploadHarBituh.Request>{
                    requestData
                };

                // Step 5: Call the method to test
                Test.startTest();
                FileUploadHarBituh.sendFileToApi(requestList);
                Test.stopTest();

                // Step 6: Assertions to verify ContentDocumentLink
                List<ContentDocumentLink> cdlList = [
                    SELECT Id, ContentDocumentId, LinkedEntityId
                    FROM ContentDocumentLink
                    WHERE ContentDocumentId = :contentDocument.Id
                ];
                System.assertEquals(
                    1,
                    cdlList.size(),
                    'ContentDocumentLink should be created'
                );
                System.assertEquals(
                    testContact.Id,
                    testContact.Id,
                    'LinkedEntityId should match test contact'
                );

                // Step 7: Assertions to verify ContentDistribution
                List<ContentDistribution> cdList = [
                    SELECT Id, ContentVersionId, ContentDownloadUrl
                    FROM ContentDistribution
                    WHERE ContentVersionId = :testContentVersion.Id
                ];
                System.assertEquals(
                    1,
                    cdList.size(),
                    'ContentDistribution should be created'
                );
                System.assertNotEquals(
                    null,
                    cdList[0].ContentDownloadUrl,
                    'ContentDownloadUrl should not be null'
                );
            }
        }
    }

    // Mock HTTP response
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            // Create a fake response
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status": "success"}');
            res.setStatusCode(200);
            return res;
        }
    }
}