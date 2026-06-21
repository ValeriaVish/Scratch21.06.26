@IsTest
class ContentDocumentLinkTriggerHandlerTest {
    @TestSetup
    static void makeData() {
        TestDataFactory.createTestData();
    }

    @isTest
    static void testAfterInsert() {
        //Arrange
        MockContactSelector mockContactSelector = new MockContactSelector();
        Test.setMock(IContactSelector.class, mockContactSelector);

        DMLFactory dmlFactory = DMLFactory.getInstance().withMocks;

        Account account = new Account(
            Id = TestUtility.getFakeId(Account.getSObjectType()),
            Name = 'Test Account'
        );

        List<Contact> contacts = mockContactSelector.selectById(
            new Set<Id>{ TestUtility.getFakeId(Contact.getSObjectType()) },
            new List<Schema.SObjectField>{ Contact.Id, Contact.Household__c }
        );

        contacts[0].Household__c = account.Id;

        ContentVersion version = new ContentVersion(
            Id = TestUtility.getFakeId(ContentVersion.getSObjectType()),
            ContentDocumentId = TestUtility.getFakeId(
                ContentDocument.getSObjectType()
            ),
            Title = 'Test File',
            PathOnClient = 'sample.jpg',
            VersionData = EncodingUtil.base64Decode('sample data'),
            Origin = 'H'
        );

        ContentDocumentLink cdl = new ContentDocumentLink(
            Id = TestUtility.getFakeId(ContentDocumentLink.getSObjectType()),
            LinkedEntityId = contacts[0].Id,
            ContentDocumentId = version.ContentDocumentId,
            Visibility = 'AllUsers',
            ShareType = 'V'
        );

        //Act
        new ContentDocumentLinkTriggerHandler(dmlFactory)
            .afterInsert(
                new List<SObject>{ cdl },
                new Map<Id, SObject>(new List<SObject>{ cdl })
            );

        System.debug(
            'inserted records : ' + JSON.serialize(DMLMock.insertedRecords)
        );

        //Assert
        Assert.areEqual(
            1,
            DMLMock.insertedRecords.size(),
            'One record should be inserted'
        );

        Assert.areEqual(
            cdl.ContentDocumentId,
            ((ContentDocumentLink) DMLMock.insertedRecords[0])
                .ContentDocumentId,
            'The same ContentDocument should be shared with Account'
        );
    }
}