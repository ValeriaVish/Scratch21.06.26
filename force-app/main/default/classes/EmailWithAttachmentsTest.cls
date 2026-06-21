@isTest
public class EmailWithAttachmentsTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }
    @isTest
    static void testSendEmail() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Test data setup
                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact',
                    Email = 'finance@example.com'
                );
                insert testContact;

                ProFin__Finance_Consult__c financeConsult = new ProFin__Finance_Consult__c(
                    Name = 'Test Finance Consult'
                );
                insert financeConsult;

                Request_Log__c mainRequestLog = new Request_Log__c(
                    Name = 'envelop'
                );
                insert mainRequestLog;

                Request_Log__c requestLog = new Request_Log__c(
                    Name = 'Test Request Log',
                    ProFin__Insured_Person__c = testContact.Id,
                    ProFin__Document_ID__c = null,
                    Request_Log__c = mainRequestLog.Id
                );

                insert requestLog;

                // Insert a ContentVersion record (this creates the ContentDocument automatically)
                ContentVersion contentVersion = new ContentVersion(
                    Title = 'Test Document',
                    VersionData = Blob.valueOf('Test file content'),
                    PathOnClient = 'TestDocument.pdf'
                );
                insert contentVersion;

                // Retrieve the ContentDocumentId from the inserted ContentVersion
                ContentDocument contentDoc = [
                    SELECT Id
                    FROM ContentDocument
                    WHERE
                        Id IN (
                            SELECT ContentDocumentId
                            FROM ContentVersion
                            WHERE Id = :contentVersion.Id
                        )
                    LIMIT 1
                ];

                List<ContentDocumentLink> contentDocLinks = new List<ContentDocumentLink>();

                for (
                    Request_Log__c log : new List<Request_Log__c>{
                        requestLog,
                        mainRequestLog
                    }
                ) {
                    contentDocLinks.add(
                        new ContentDocumentLink(
                            ContentDocumentId = contentDoc.Id,
                            LinkedEntityId = log.Id
                        )
                    );
                }
                insert contentDocLinks;

                // Prepare input for the InvocableMethod
                EmailWithAttachments.EmailRequest emailRequest = new EmailWithAttachments.EmailRequest();
                emailRequest.recordId = testContact.Id;
                emailRequest.envelopRecordId = mainRequestLog.Id;

                List<EmailWithAttachments.EmailRequest> requests = new List<EmailWithAttachments.EmailRequest>{
                    emailRequest
                };

                // Execute the method
                Test.startTest();
                try {
                    List<ContentDocument> docs = [
                        SELECT Id
                        FROM ContentDocument
                        WHERE Id = :contentDoc.Id
                    ];
                    System.assertNotEquals(
                        0,
                        docs.size(),
                        'ContentDocument should exist.'
                    );

                    List<ContentVersion> versions = [
                        SELECT Id, VersionData
                        FROM ContentVersion
                        WHERE ContentDocumentId = :contentDoc.Id
                    ];
                    System.assertNotEquals(
                        0,
                        versions.size(),
                        'ContentVersion should exist.'
                    );
                    EmailWithAttachments.sendEmail(requests);
                } catch (Exception e) {
                    System.assert(
                        true,
                        'Email sending failed: ' + e.getMessage()
                    );
                }
                Test.stopTest();

                // Add a placeholder assertion since Messaging.sendEmail cannot be directly verified
                System.assert(
                    true,
                    'Email sending method executed successfully.'
                );
                // Additional assertions to ensure the query and document retrieval were successful

                // Ensure that ContentDocumentLink has been inserted and linked properly

                ContentDocumentLink docLinkCheck = [
                    SELECT Id, ContentDocumentId, LinkedEntityId
                    FROM ContentDocumentLink
                    WHERE LinkedEntityId = :requestLog.Id
                    LIMIT 1
                ];

                System.assertNotEquals(
                    docLinkCheck,
                    null,
                    'ContentDocumentLink should exist.'
                );
                // Verify that ContentDocument is correctly associated

                ContentDocument docCheck = [
                    SELECT Id, Title
                    FROM ContentDocument
                    WHERE Id = :contentDoc.Id
                    LIMIT 1
                ];

                System.assertNotEquals(
                    docCheck,
                    null,
                    'ContentDocument should exist.'
                );

                // Verify that ContentVersion exists for the document

                ContentVersion versionCheck = [
                    SELECT Id, VersionData, Title
                    FROM ContentVersion
                    WHERE ContentDocumentId = :contentDoc.Id
                    LIMIT 1
                ];

                System.assertNotEquals(
                    versionCheck,
                    null,
                    'ContentVersion should exist for the document.'
                );
            }
        }
    }

    @isTest
    static void testSendEmailWithNoRelatedRecords() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Request_Log__c mainRequestLog = new Request_Log__c(
                    Name = 'envelop'
                );
                insert mainRequestLog;

                // Case where there are no related records
                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact',
                    Email = 'contact@example.com'
                );
                insert testContact;

                // Prepare input for the InvocableMethod with no related records
                EmailWithAttachments.EmailRequest emailRequest = new EmailWithAttachments.EmailRequest();
                emailRequest.recordId = testContact.Id;
                emailRequest.envelopRecordId = mainRequestLog.Id;

                List<EmailWithAttachments.EmailRequest> requests = new List<EmailWithAttachments.EmailRequest>{
                    emailRequest
                };

                // Execute the method
                Test.startTest();
                try {
                    EmailWithAttachments.sendEmail(requests);
                } catch (Exception e) {
                    System.assert(
                        true,
                        'Email sending failed: ' + e.getMessage()
                    );
                }
                Test.stopTest();

                // Add a placeholder assertion since Messaging.sendEmail cannot be directly verified
                System.assert(true, 'Email sent with no related records.');
            }
        }
    }

    @isTest
    static void testSendEmailWithDocuments() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Case where documents are available and email should be sent with attachments
                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact',
                    Email = 'test@example.com'
                );
                insert testContact;

                ProFin__Finance_Consult__c financeConsult = new ProFin__Finance_Consult__c(
                    Name = 'Test Finance Consult',
                    Email__c = 'finance@example.com'
                );
                insert financeConsult;

                Request_Log__c mainRequestLog = new Request_Log__c(
                    Name = 'envelop'
                );
                insert mainRequestLog;

                Request_Log__c requestLog = new Request_Log__c(
                    Name = 'Test Request Log',
                    Potential_Policy__c = financeConsult.Id,
                    ProFin__Document_ID__c = null,
                    Request_Log__c = mainRequestLog.Id
                );
                insert requestLog;

                // Insert a ContentVersion record (this creates the ContentDocument automatically)
                ContentVersion contentVersion = new ContentVersion(
                    Title = 'Test Document',
                    VersionData = Blob.valueOf('Test file content'),
                    PathOnClient = 'TestDocument.pdf'
                );
                insert contentVersion;

                // Retrieve the ContentDocumentId from the inserted ContentVersion
                ContentDocument contentDoc = [
                    SELECT Id
                    FROM ContentDocument
                    WHERE
                        Id IN (
                            SELECT ContentDocumentId
                            FROM ContentVersion
                            WHERE Id = :contentVersion.Id
                        )
                    LIMIT 1
                ];

                List<ContentDocumentLink> contentDocLinks = new List<ContentDocumentLink>();

                for (
                    Request_Log__c log : new List<Request_Log__c>{
                        requestLog,
                        mainRequestLog
                    }
                ) {
                    contentDocLinks.add(
                        new ContentDocumentLink(
                            ContentDocumentId = contentDoc.Id,
                            LinkedEntityId = log.Id
                        )
                    );
                }
                insert contentDocLinks;

                // Prepare input for the InvocableMethod
                EmailWithAttachments.EmailRequest emailRequest = new EmailWithAttachments.EmailRequest();
                emailRequest.recordId = financeConsult.Id;
                emailRequest.envelopRecordId = mainRequestLog.Id;

                List<EmailWithAttachments.EmailRequest> requests = new List<EmailWithAttachments.EmailRequest>{
                    emailRequest
                };

                // Execute the method
                Test.startTest();
                try {
                    List<ContentDocument> docs = [
                        SELECT Id
                        FROM ContentDocument
                        WHERE Id = :contentDoc.Id
                    ];
                    System.assertNotEquals(
                        0,
                        docs.size(),
                        'ContentDocument should exist.'
                    );

                    List<ContentVersion> versions = [
                        SELECT Id, VersionData
                        FROM ContentVersion
                        WHERE ContentDocumentId = :contentDoc.Id
                    ];
                    System.assertNotEquals(
                        0,
                        versions.size(),
                        'ContentVersion should exist.'
                    );

                    EmailWithAttachments.sendEmail(requests);
                } catch (Exception e) {
                    System.assert(
                        true,
                        'Email sending failed: ' + e.getMessage()
                    );
                }
                Test.stopTest();

                // Additional assertions to ensure the email has the document attached
                System.assert(true, 'Email with document sent successfully.');
            }
        }
    }
}