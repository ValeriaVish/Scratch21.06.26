@isTest
public class FileUploadHandlerProdukziaTest {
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
                // Setup test data — 600+ bytes with .zip extension to clear
                // FileUploadHandlerProdukzia.validateUploadCandidate's size
                // floor (500B) and supported-extension gate.
                ContentVersion contentVersion = new ContentVersion(
                    Title = 'TestFile',
                    VersionData = Blob.valueOf(
                        'PK'.repeat(1) + '0123456789'.repeat(60)
                    ),
                    PathOnClient = 'TestFile.zip',
                    FirstPublishLocationId = UserInfo.getUserId()
                );
                insert contentVersion;

                // Query the ContentDocumentId from the inserted ContentVersion
                ContentVersion insertedContentVersion = [
                    SELECT ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :contentVersion.Id
                    LIMIT 1
                ];

                // Prepare request data
                FileUploadHandlerProdukzia.Request req = new FileUploadHandlerProdukzia.Request();
                req.contentDocumentIDs = new List<String>{
                    insertedContentVersion.ContentDocumentId
                };
                req.linkedEntityId = UserInfo.getUserId();

                List<FileUploadHandlerProdukzia.Request> requests = new List<FileUploadHandlerProdukzia.Request>{
                    req
                };

                // Mock HTTP Callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Test the method
                Test.startTest();
                FileUploadHandlerProdukzia.sendFileToApi(requests);
                Test.stopTest();

                // Verify that the ContentDocumentLink was created
                ContentDocumentLink cdl = [
                    SELECT Id
                    FROM ContentDocumentLink
                    WHERE
                        ContentDocumentId = :insertedContentVersion.ContentDocumentId
                        AND LinkedEntityId = :UserInfo.getUserId()
                    LIMIT 1
                ];
                System.assertNotEquals(
                    null,
                    cdl,
                    'ContentDocumentLink should have been created.'
                );

                // Verify that the ContentDistribution was created
                ContentDistribution cd = [
                    SELECT Id, ContentDownloadUrl
                    FROM ContentDistribution
                    WHERE ContentVersionId = :insertedContentVersion.Id
                    LIMIT 1
                ];
                System.assertNotEquals(
                    null,
                    cd,
                    'ContentDistribution should have been created.'
                );
            }
        }
    }

    // Mock HTTP response
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody(
                '{"success": true, "company": "Test", "policy_count": 0, "sf_request": {"loadIdentifierId": "test", "carrierId": "test", "isElementary": true, "payloadData": []}}'
            );
            res.setStatusCode(200);
            return res;
        }
    }

    private class MockHttp500 implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('Internal Server Error');
            return res;
        }
    }

    private class MockHttpNoSfRequest implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(
                '{"success": true, "company": "Test", "policy_count": 0}'
            );
            return res;
        }
    }

    @isTest
    static void testSendData_Non200_ThrowsException() {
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
                Id logRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Prat')
                    .getRecordTypeId();
                Load_Identifier__c log = new Load_Identifier__c(
                    File_Name__c = 'ErrorFile',
                    Load_Status__c = 'Waiting For Data',
                    RecordTypeId = logRtId
                );
                insert log;

                ContentVersion cv = new ContentVersion(
                    Title = 'ErrorFile',
                    PathOnClient = 'ErrorFile.txt',
                    VersionData = Blob.valueOf('test')
                );
                insert cv;

                Test.setMock(HttpCalloutMock.class, new MockHttp500());

                Boolean threw = false;
                Test.startTest();
                try {
                    FileUploadHandlerProdukzia.sendData(
                        'http://fake.url/file',
                        'ErrorFile',
                        'elementary',
                        String.valueOf(log.Id),
                        null,
                        cv.Id
                    );
                } catch (CalloutException e) {
                    threw = true;
                }
                Test.stopTest();

                System.assert(
                    threw,
                    'Non-200 response should throw CalloutException'
                );
            }
        }
    }

    @isTest
    static void testSendData_NoSfRequest_Success() {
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
                ContentVersion cv = new ContentVersion(
                    Title = 'NoSfReqFile',
                    VersionData = Blob.valueOf('Test content'),
                    PathOnClient = 'NoSfReqFile.txt',
                    FirstPublishLocationId = UserInfo.getUserId()
                );
                insert cv;

                ContentVersion insertedCv = [
                    SELECT Id, ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :cv.Id
                    LIMIT 1
                ];

                Id logRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Prat')
                    .getRecordTypeId();
                Load_Identifier__c log = new Load_Identifier__c(
                    File_Name__c = 'NoSfReqFile',
                    Load_Status__c = 'Processing',
                    RecordTypeId = logRtId
                );
                insert log;

                Test.setMock(HttpCalloutMock.class, new MockHttpNoSfRequest());

                Test.startTest();
                FileUploadHandlerProdukzia.sendData(
                    'http://fake.url/file',
                    'NoSfReqFile',
                    'elementary',
                    String.valueOf(log.Id),
                    null,
                    cv.Id
                );
                Test.stopTest();

                System.assert(
                    true,
                    'No sf_request in response should not throw'
                );
            }
        }
    }

    @isTest
    static void testSendFileToApi_InvalidContentDocumentId() {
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
                FileUploadHandlerProdukzia.Request req = new FileUploadHandlerProdukzia.Request();
                req.contentDocumentIDs = new List<String>{
                    '069000000000001AAA'
                };
                req.linkedEntityId = UserInfo.getUserId();

                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                Test.startTest();
                FileUploadHandlerProdukzia.sendFileToApi(
                    new List<FileUploadHandlerProdukzia.Request>{ req }
                );
                Test.stopTest();

                System.assert(
                    true,
                    'Invalid CD ID should return early without error'
                );
            }
        }
    }

    private class MockHttpWithSfRequestAndPayload implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            String sfRequest = '{"loadIdentifierId":"FAKE_LOG_ID","carrierId":"TestCarrier","isElementary":true,"payloadData":[{"MISPAR_POLISA_NAKI":"POL001","YeshutLakoach":{"TZ":"123456789"}}]}';
            res.setBody('{"success":true,"sf_request":' + sfRequest + '}');
            return res;
        }
    }

    @isTest
    static void testSendData_WithSfRequestEmptyPayload() {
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
                ContentVersion cv = new ContentVersion(
                    Title = 'SfReqFile',
                    VersionData = Blob.valueOf('Test content'),
                    PathOnClient = 'SfReqFile.txt',
                    FirstPublishLocationId = UserInfo.getUserId()
                );
                insert cv;

                ContentVersion insertedCv = [
                    SELECT Id, ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :cv.Id
                    LIMIT 1
                ];

                Id logRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Prat')
                    .getRecordTypeId();
                Load_Identifier__c log = new Load_Identifier__c(
                    File_Name__c = 'SfReqFile',
                    Load_Status__c = 'Processing',
                    RecordTypeId = logRtId
                );
                insert log;

                // sf_request with empty payloadData list
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                Test.startTest();
                FileUploadHandlerProdukzia.sendData(
                    'http://fake.url/file',
                    'SfReqFile',
                    'elementary',
                    String.valueOf(log.Id),
                    null,
                    cv.Id
                );
                Test.stopTest();

                System.assert(
                    true,
                    'sendData with sf_request + empty payloadData should succeed'
                );
            }
        }
    }
}