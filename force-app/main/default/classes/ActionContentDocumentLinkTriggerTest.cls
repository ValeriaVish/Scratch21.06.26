@IsTest
public class ActionContentDocumentLinkTriggerTest {
    @IsTest
    static void testContentDocumentLinkTrigger() {
        // 1. Create a dummy record to link the file to
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        // 2. Create a ContentVersion (this is how Salesforce creates files)
        ContentVersion cv = new ContentVersion(
            Title = 'Test File',
            PathOnClient = 'testfile.txt',
            VersionData = Blob.valueOf('Test file content')
        );
        insert cv;

        // 3. Query the created ContentDocument
        ContentVersion cvInserted = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];

        // 4. Create ContentDocumentLink (this fires the trigger)
        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = cvInserted.ContentDocumentId,
            LinkedEntityId = acc.Id,
            ShareType = 'V', // Viewer
            Visibility = 'AllUsers'
        );
        insert cdl;
    }
}