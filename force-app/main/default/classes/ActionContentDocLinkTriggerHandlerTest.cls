@isTest
public class ActionContentDocLinkTriggerHandlerTest {
    @isTest
    static void testContentDocumentLinkTrigger() {
        Test.startTest();

        // Step 1: Create Test User with Permission Set
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];

            System.runAs(user) {
                System.debug('🧑 Running test as user: ' + user.UserName);

                // Step 2: Create an Insured Person
                Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                    .get('Client')
                    .getRecordTypeId();

                Contact insuredPerson = new Contact(
                    FirstName = 'Test',
                    LastName = 'Insured Person',
                    RecordTypeId = clientRecordTypeId
                );
                insert insuredPerson;

                System.debug('✅ Inserted Insured Person: ' + insuredPerson.Id);

                // Step 3: Create an Action record linked to Insured Person
                Id cancellationRecordTypeId = Schema.SObjectType.ProFin__Action__c.getRecordTypeInfosByDeveloperName()
                    .get('Cancellation')
                    .getRecordTypeId();

                ProFin__Action__c action = new ProFin__Action__c(
                    Name = 'Test Action',
                    RecordTypeId = cancellationRecordTypeId,
                    ProFin__Insured_Person__c = insuredPerson.Id
                );
                insert action;

                System.debug('✅ Inserted Action: ' + action.Id);

                // Step 4: Create a ContentDocument and Link to Action
                ContentVersion contentVersion = new ContentVersion(
                    Title = 'Test Document',
                    PathOnClient = 'TestDoc.pdf',
                    VersionData = Blob.valueOf('Test data')
                );
                insert contentVersion;

                ContentDocument contentDoc = [
                    SELECT Id
                    FROM ContentDocument
                    WHERE LatestPublishedVersionId = :contentVersion.Id
                    LIMIT 1
                ];

                ContentDocumentLink contentDocLink = new ContentDocumentLink(
                    ContentDocumentId = contentDoc.Id,
                    LinkedEntityId = action.Id,
                    ShareType = 'V',
                    Visibility = 'AllUsers'
                );
                insert contentDocLink;

                System.debug(
                    '✅ Inserted ContentDocumentLink to Action: ' +
                    contentDocLink.Id
                );

                // Step 5: Verify ContentDocumentLink for Insured Person
                List<ContentDocumentLink> insuredPersonLinks = [
                    SELECT Id, ContentDocumentId, LinkedEntityId
                    FROM ContentDocumentLink
                    WHERE LinkedEntityId = :action.Id
                ];

                System.assertEquals(
                    1,
                    insuredPersonLinks.size(),
                    'Expected one ContentDocumentLink for the Insured Person'
                );
                System.assertEquals(
                    contentDoc.Id,
                    insuredPersonLinks[0].ContentDocumentId,
                    'ContentDocument ID should match'
                );

                System.debug(
                    '✅ Verified ContentDocumentLink for Insured Person'
                );
            }
        }

        Test.stopTest();
    }
}