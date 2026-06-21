@isTest
public class ApplicationFileUploadControllerTest {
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
                // Test data setup: Create ContentDocument, ContentVersion, and related objects
                Account acc = new Account(Name = 'Test Account');
                insert acc;

                // Create a content document
                ContentVersion cv = new ContentVersion(
                    Title = 'Test File',
                    VersionData = Blob.valueOf('Test data'),
                    PathOnClient = 'TestFile.txt',
                    FirstPublishLocationId = acc.Id
                );
                insert cv;

                // Query the ContentVersion to retrieve ContentDocumentId
                ContentVersion insertedCV = [
                    SELECT Id, ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :cv.Id
                    LIMIT 1
                ];

                // Set up test request data
                ApplicationFileUploadController.Request request = new ApplicationFileUploadController.Request();
                request.contentDocumentIDs = new List<String>{
                    insertedCV.ContentDocumentId
                };
                request.linkedEntityId = acc.Id;
                request.recordId = acc.Id;

                List<ApplicationFileUploadController.Request> requests = new List<ApplicationFileUploadController.Request>{
                    request
                };

                // Mock the HTTP callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Start test context for future method
                Test.startTest();

                // Invoke the method
                ApplicationFileUploadController.sendFileToApi(requests);

                Test.stopTest();

                // Validate that the ContentDocumentLink was created
                List<ContentDocumentLink> cdl = [
                    SELECT Id, LinkedEntityId, ContentDocumentId
                    FROM ContentDocumentLink
                    WHERE LinkedEntityId = :acc.Id
                ];
                System.assertEquals(
                    1,
                    cdl.size(),
                    'ContentDocumentLink should be created.'
                );
                System.assertEquals(
                    insertedCV.ContentDocumentId,
                    cdl[0].ContentDocumentId,
                    'ContentDocumentId should match.'
                );

                // Validate that the ContentDistribution was created
                List<ContentDistribution> cdList = [
                    SELECT Id, ContentVersionId
                    FROM ContentDistribution
                    WHERE ContentVersionId = :insertedCV.Id
                ];
                System.assertEquals(
                    1,
                    cdList.size(),
                    'ContentDistribution should be created.'
                );
            }
        }
    }

    @isTest
    static void testSendFileToApiWithExistingLink() {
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
                // Test data setup: Create ContentDocument, ContentVersion, and related objects
                Account acc = new Account(Name = 'Test Account');
                insert acc;

                // Create a content document
                ContentVersion cv = new ContentVersion(
                    Title = 'Test File',
                    VersionData = Blob.valueOf('Test data'),
                    PathOnClient = 'TestFile.txt',
                    FirstPublishLocationId = acc.Id
                );
                insert cv;

                // Query the ContentVersion to retrieve ContentDocumentId
                ContentVersion insertedCV = [
                    SELECT Id, ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :cv.Id
                    LIMIT 1
                ];

                // Set up test request data
                ApplicationFileUploadController.Request request = new ApplicationFileUploadController.Request();
                request.contentDocumentIDs = new List<String>{
                    insertedCV.ContentDocumentId
                };
                request.linkedEntityId = acc.Id;
                request.recordId = acc.Id;

                List<ApplicationFileUploadController.Request> requests = new List<ApplicationFileUploadController.Request>{
                    request
                };

                // Mock the HTTP callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Start test context for future method
                Test.startTest();

                // Invoke the method
                ApplicationFileUploadController.sendFileToApi(requests);

                Test.stopTest();

                // Validate that the ContentDocumentLink was created
                List<ContentDocumentLink> cdl = [
                    SELECT Id, LinkedEntityId, ContentDocumentId
                    FROM ContentDocumentLink
                    WHERE LinkedEntityId = :acc.Id
                ];
                System.assertEquals(
                    1,
                    cdl.size(),
                    'ContentDocumentLink should be created.'
                );
                System.assertEquals(
                    insertedCV.ContentDocumentId,
                    cdl[0].ContentDocumentId,
                    'ContentDocumentId should match.'
                );

                // Validate that the ContentDistribution was created
                List<ContentDistribution> cdList = [
                    SELECT Id, ContentVersionId
                    FROM ContentDistribution
                    WHERE ContentVersionId = :insertedCV.Id
                ];
                System.assertEquals(
                    1,
                    cdList.size(),
                    'ContentDistribution should be created.'
                );
            }
        }
    }

    // Mock HTTP response class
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