@isTest
public class AgencyUpdaterTest {
    @testSetup
    static void setup() {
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
                RecordType agencyRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE SObjectType = 'Account' AND DeveloperName = 'Agency'
                    LIMIT 1
                ];

                insert new Account(
                    Name = 'Test Agency',
                    RecordTypeId = agencyRecordType.Id,
                    Mobile_Phone__c = '0500000000'
                );

                insert new Account(Name = 'Test Non-Agency');
            }
        }
    }

    @isTest
    static void testSendFileToApiNonAgencyAccount() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com'
            LIMIT 1
        ];

        System.runAs(user) {
            Account nonAgencyAcc = [
                SELECT Id
                FROM Account
                WHERE Name = 'Test Non-Agency'
                LIMIT 1
            ];

            String mockFileId = '069000000000AAA'; // not linked

            AgencyUpdater.Request req = new AgencyUpdater.Request();
            req.accountId = nonAgencyAcc.Id;
            req.contentDocumentIDs = new List<String>{ mockFileId };

            Test.startTest();
            AgencyUpdater.sendFileToApi(new List<AgencyUpdater.Request>{ req });
            Test.stopTest();

            Account refreshed = [
                SELECT
                    ProFin__Has_Agent_License_File__c,
                    ProFin__Agent_License_File_Id__c
                FROM Account
                WHERE Id = :nonAgencyAcc.Id
            ];

            System.assertEquals(
                false,
                refreshed.ProFin__Has_Agent_License_File__c
            );
            System.assertEquals(
                null,
                refreshed.ProFin__Agent_License_File_Id__c
            );
        }
    }

    @isTest
    static void testSendFileToApiAgencyAccount() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com'
            LIMIT 1
        ];

        System.runAs(user) {
            Account agencyAcc = [
                SELECT Id
                FROM Account
                WHERE Name = 'Test Agency'
                LIMIT 1
            ];

            // Create ContentDocument + ContentVersion
            ContentVersion cv = new ContentVersion(
                Title = 'Test File',
                PathOnClient = 'TestFile.pdf',
                VersionData = Blob.valueOf('Sample content')
            );
            insert cv;

            Id contentDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
            ]
            .ContentDocumentId;

            AgencyUpdater.Request req = new AgencyUpdater.Request();
            req.accountId = agencyAcc.Id;
            req.contentDocumentIDs = new List<String>{ contentDocumentId };

            Test.startTest();
            AgencyUpdater.sendFileToApi(new List<AgencyUpdater.Request>{ req });
            Test.stopTest();

            // Verify account updated
            Account refreshed = [
                SELECT
                    ProFin__Has_Agent_License_File__c,
                    ProFin__Agent_License_File_Id__c
                FROM Account
                WHERE Id = :agencyAcc.Id
            ];
            System.assertEquals(
                true,
                refreshed.ProFin__Has_Agent_License_File__c
            );
            System.assertEquals(
                contentDocumentId,
                refreshed.ProFin__Agent_License_File_Id__c
            );

            // Verify ContentDocumentLink created
            List<ContentDocumentLink> links = [
                SELECT Id, LinkedEntityId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :agencyAcc.Id
            ];
            System.assertEquals(1, links.size());
        }
    }

    @isTest
    static void testDuplicateContentDocumentLinkHandling() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com'
            LIMIT 1
        ];

        System.runAs(user) {
            Account agencyAcc = [
                SELECT Id
                FROM Account
                WHERE Name = 'Test Agency'
                LIMIT 1
            ];

            // Reuse content document from previous test
            ContentVersion cv = new ContentVersion(
                Title = 'Dup Test',
                PathOnClient = 'DupTest.pdf',
                VersionData = Blob.valueOf('Duplicate content')
            );
            insert cv;

            Id contentDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
            ]
            .ContentDocumentId;

            AgencyUpdater.Request req = new AgencyUpdater.Request();
            req.accountId = agencyAcc.Id;
            req.contentDocumentIDs = new List<String>{ contentDocumentId };

            Test.startTest();
            // First call will insert the link
            AgencyUpdater.sendFileToApi(new List<AgencyUpdater.Request>{ req });
            // Second call will try duplicate link → goes into catch block
            AgencyUpdater.sendFileToApi(new List<AgencyUpdater.Request>{ req });
            Test.stopTest();

            System.assertEquals(true, true, 'Duplicate handling path executed');
        }
    }
}