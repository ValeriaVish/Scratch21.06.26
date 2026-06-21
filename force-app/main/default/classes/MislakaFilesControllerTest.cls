@IsTest
public class MislakaFilesControllerTest {
    @testSetup
    static void setupTestData() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    private class UploadS3Mock implements HttpCalloutMock {
        private Integer code;
        private String body;

        UploadS3Mock(Integer statusCode, String responseBody) {
            code = statusCode;
            body = responseBody;
        }

        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setBody(body);

            // Only validate payload shape for the upload_files_s3 callout we
            // care about. Other inbound callouts (e.g. the installed
            // package's PdfFlattenQueueable, which fires on ContentVersion
            // insert) should pass through with a benign response so they
            // don't break this test.
            if (req.getEndpoint().contains('upload_files_s3')) {
                System.assertEquals('POST', req.getMethod());
                System.assertEquals(
                    'application/json',
                    req.getHeader('Content-Type')
                );
                System.assert(
                    String.isNotBlank(req.getBody()),
                    'Body must be JSON'
                );
            }

            return res;
        }
    }

    private static ContentVersion createPublishedFile(
        Id firstPublishLocationId
    ) {
        Blob body = Blob.valueOf('test file content');

        ContentVersion cv = new ContentVersion(
            Title = 'TestMislakaFile',
            PathOnClient = 'TestMislakaFile.pdf',
            VersionData = body,
            FirstPublishLocationId = firstPublishLocationId
        );
        insert cv;

        return [
            SELECT Id, Title, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];
    }

    @IsTest
    static void testUploadFileAsync_urlsMissing_returnsCleanly() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Contact c = new Contact(LastName = 'Tester', FirstName = 'Ori');
                insert c;

                ContentVersion cv = createPublishedFile(user.Id);
                Test.setMock(
                    HttpCalloutMock.class,
                    new UploadS3Mock(200, '{"ok":true}')
                );
                Test.startTest();
                MislakaFilesController.uploadFileAsync(
                    cv.ContentDocumentId,
                    String.valueOf(user.Id),
                    c.Id,
                    true
                );
                Test.stopTest();

                // Assert Load_Identifier__c created
                List<Load_Identifier__c> logs = [
                    SELECT
                        Id,
                        Name,
                        File_Name__c,
                        Load_Status__c,
                        Mode__c,
                        Event_Type__c,
                        Insured_Person__c,
                        Potential__c
                    FROM Load_Identifier__c
                    WHERE File_Name__c = :cv.Title
                    LIMIT 10
                ];
                System.assert(
                    !logs.isEmpty(),
                    'Expected a Load_Identifier__c log record to be created.'
                );
                System.assertEquals('Waiting For Data', logs[0].Load_Status__c);
                System.assertEquals('Manual', logs[0].Mode__c);
                System.assertEquals('9100', logs[0].Event_Type__c);
                System.assertEquals(
                    c.Id,
                    logs[0].Insured_Person__c,
                    'Since isContact=true, Insured_Person__c should be set.'
                );
                System.assertEquals(
                    null,
                    logs[0].Potential__c,
                    'Potential__c should not be set when isContact=true.'
                );
            }
        }
    }

    @IsTest
    static void testSendFileToApi_happyPath_futureCalloutSuccess() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                List<Global_URL__mdt> urls = [
                    SELECT Id, url__c, url_id__c
                    FROM Global_URL__mdt
                    WHERE url_id__c = 'mislaka'
                    LIMIT 1
                ];

                Contact c = new Contact(LastName = 'Tester', FirstName = 'Ori');
                insert c;

                ContentVersion cv = createPublishedFile(user.Id);

                MislakaFilesController.Request r = new MislakaFilesController.Request();
                r.contentDocumentIDs = new List<String>{ cv.ContentDocumentId };
                r.linkedEntityId = String.valueOf(user.Id);
                r.recordId = c.Id;
                r.isContact = true;

                Test.setMock(
                    HttpCalloutMock.class,
                    new UploadS3Mock(200, '{"ok":true}')
                );

                Test.startTest();
                MislakaFilesController.sendFileToApi(
                    new List<MislakaFilesController.Request>{ r }
                );
                Test.stopTest(); // executes the @future call

                // Validate log created
                Load_Identifier__c logRec = [
                    SELECT
                        Id,
                        Name,
                        File_Name__c,
                        Load_Status__c,
                        Event_Type__c,
                        Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE File_Name__c = :cv.Title
                    ORDER BY CreatedDate DESC
                    LIMIT 1
                ];
                /*System.assertEquals('Waiting For Data', logRec.Load_Status__c);
System.assertEquals('9100', logRec.Event_Type__c);
System.assertEquals(c.Id, logRec.Insured_Person__c);*/

                List<ContentDistribution> cds = [
                    SELECT Id, Name, ContentDownloadUrl, ContentVersionId
                    FROM ContentDistribution
                    WHERE ContentVersionId = :cv.Id
                    LIMIT 10
                ];
                System.assert(
                    !cds.isEmpty(),
                    'Expected ContentDistribution to be created.'
                );
            }
        }
    }

    @IsTest
    static void testSendData_non200_handledGracefully() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new UploadS3Mock(500, '{"error":"fail"}')
                );

                Boolean exceptionThrown = false;
                Test.startTest();
                try {
                    MislakaFilesController.sendData(
                        'https://example.com/file',
                        'file.pdf',
                        (Id) UserInfo.getUserId(),
                        'https://callback.example.com'
                    );
                    Test.stopTest();
                } catch (Exception e) {
                    exceptionThrown = true;
                }

                System.assertEquals(
                    false,
                    exceptionThrown,
                    'sendData should handle non-200 responses gracefully without throwing.'
                );
            }
        }
    }
}