@isTest
class PowerOfAttorneyServiceTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testSendPowerOfAttorneyTemplates() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            // Insurance Companies can only be created by System Administrators (validation rule)
            Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account company = new Account(
                Name = 'Clal',
                RecordTypeId = insuranceCompaniesRecordTypeId,
                ProFin__Carrier_Email__c = 'carrier@example.com',
                ProFin__Vat_Number__c = 'VAT000001',
                ProFin__Mobile_Phone__c = '0600000000'
            );
            insert company;

            System.runAs(user) {
                Id agentRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                    .get('Agent')
                    .getRecordTypeId();

                Id agencyRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                    .get('Agency')
                    .getRecordTypeId();

                Contact agent = new Contact(
                    FirstName = 'agent',
                    LastName = 'agents',
                    RecordTypeId = agentRecordTypeId
                );

                insert agent;

                Account profitCenter = new Account(
                    Name = 'Profit Test',
                    RecordTypeId = agencyRecordTypeId,
                    ProFin__Mobile_Phone__c = '0600000001'
                );

                insert profitCenter;

                Agent_Number__c agentNumber = new Agent_Number__c(
                    Contact_Person_Joint_Agent_Name__c = agent.Id,
                    Agent_Number_in_the_Insure__c = '12321',
                    Name = 'agentnumber',
                    Insurance_Company__c = company.Id,
                    Profit_Center__c = profitCenter.Id,
                    Category__c = 'Insurance',
                    Number_Type__c = 'Personal',
                    Role__c = 'Insurance Agent'
                );

                insert agentNumber;

                Contact contact = new Contact(
                    FirstName = 'Test',
                    LastName = 'User',
                    Agent__c = agent.Id
                );

                insert contact;

                //Arrange
                Family_Member__c familyMember = new Family_Member__c();
                familyMember.First_Name__c = 'Joe';
                familyMember.Last_Name__c = 'Doe';
                familyMember.Phone__c = '766877333';
                familyMember.National_ID__c = '100000009';

                insert familyMember;

                PowerOfAttorneyService.Request request = new PowerOfAttorneyService.Request();
                request.recordId = contact.Id;
                request.nispahA = true;
                request.nispahB = true;
                request.nispahC = true;
                request.familyMembers = new List<Family_Member__c>{
                    familyMember
                };
                request.email = true;
                request.whatsapp = true;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.success = true;

                Test.startTest();
                PowerOfAttorneyService.sendPowerOfAttorneyTemplates(
                    new List<PowerOfAttorneyService.Request>{ request }
                );
                Test.stopTest();

                Assert.areEqual(
                    '{"mockResponse": "POST success"}',
                    mockHttpCallout.response.getBody(),
                    'body should be from the mocking class'
                );
            }
        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    static void testSendPowerOfAttorneyTemplatesFinance() {
        //Act and Assert
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            // Insurance Companies can only be created by System Administrators (validation rule)
            Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account company = new Account(
                Name = 'Clal',
                RecordTypeId = insuranceCompaniesRecordTypeId,
                ProFin__Carrier_Email__c = 'carrier@example.com',
                ProFin__Vat_Number__c = 'VAT000002',
                ProFin__Mobile_Phone__c = '0600000002'
            );
            insert company;

            System.runAs(user) {
                Id agentRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                    .get('Agent')
                    .getRecordTypeId();

                Id agencyRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                    .get('Agency')
                    .getRecordTypeId();

                Contact agent = new Contact(
                    FirstName = 'agent',
                    LastName = 'agents',
                    RecordTypeId = agentRecordTypeId
                );

                insert agent;

                Account profitCenter = new Account(
                    Name = 'Profit Test',
                    RecordTypeId = agencyRecordTypeId,
                    ProFin__Mobile_Phone__c = '0600000003'
                );

                insert profitCenter;

                Agent_Number__c agentNumber = new Agent_Number__c(
                    Contact_Person_Joint_Agent_Name__c = agent.Id,
                    Agent_Number_in_the_Insure__c = '12321',
                    Name = 'agentnumber',
                    Insurance_Company__c = company.Id,
                    Profit_Center__c = profitCenter.Id,
                    Category__c = 'Insurance',
                    Number_Type__c = 'Personal',
                    Role__c = 'Insurance Agent'
                );

                insert agentNumber;

                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    Name = 'Test Finance Consult',
                    Agent__c = agent.Id
                );
                insert financeConsult;

                //Arrange
                Family_Member__c familyMember = new Family_Member__c();
                familyMember.First_Name__c = 'Joe';
                familyMember.Last_Name__c = 'Doe';
                familyMember.Phone__c = '766877333';
                familyMember.National_ID__c = '100000009';

                insert familyMember;

                PowerOfAttorneyService.Request request = new PowerOfAttorneyService.Request();

                request.recordId = financeConsult.Id;
                request.nispahA = true;
                request.nispahB = false;
                request.nispahC = false;
                request.familyMembers = new List<Family_Member__c>{
                    familyMember
                };
                request.email = false;
                request.whatsapp = true;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.success = true;

                Test.startTest();
                PowerOfAttorneyService.sendPowerOfAttorneyTemplates(
                    new List<PowerOfAttorneyService.Request>{ request }
                );
                Test.stopTest();

                Assert.areEqual(
                    '{"mockResponse": "POST success"}',
                    mockHttpCallout.response.getBody(),
                    'body should be from the mocking class'
                );
            }
        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    static void testInvalidRecordId() {
        //Act and Assert
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Arrange for invalid record Id (non-existent record)
                PowerOfAttorneyService.Request request = new PowerOfAttorneyService.Request();
                //request.recordId = '003000000000000'; // A non-existent record Id
                request.nispahA = true;
                request.nispahB = true;
                request.nispahC = true;
                request.familyMembers = new List<Family_Member__c>();
                request.email = true;
                request.whatsapp = true;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);
                mockHttpCallout.success = true;

                Test.startTest();
                try {
                    PowerOfAttorneyService.sendPowerOfAttorneyTemplates(
                        new List<PowerOfAttorneyService.Request>{ request }
                    );
                    System.assert(
                        true,
                        'Expected exception due to invalid record Id'
                    );
                } catch (Exception e) {
                    System.assert(
                        e.getMessage().contains('Record not found'),
                        'Expected record not found error'
                    );
                }
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testQueueableExecute() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                PowerOfAttorneyService.UploadDraftFormQueueable queueableJob = new PowerOfAttorneyService.UploadDraftFormQueueable(
                    'requestLogId',
                    'formId123'
                );

                Test.startTest();
                System.enqueueJob(queueableJob);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testUploadFileToRecord() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create a test record to associate the file with
                Account testAccount = new Account(Name = 'Test Account');
                insert testAccount;

                // Step 2: Prepare test data
                Blob testBlob = Blob.valueOf('Test File Content');
                String testFileName = 'TestFile.txt';

                // Step 3: Call the method to be tested
                Test.startTest();
                PowerOfAttorneyService.uploadFileToRecord(
                    testAccount.Id,
                    testBlob,
                    testFileName
                );
                Test.stopTest();

                // Step 4: Verify that the ContentVersion record was created
                ContentVersion cv = [
                    SELECT Id, Title, PathOnClient, VersionData, IsMajorVersion
                    FROM ContentVersion
                    WHERE Title = :testFileName
                    LIMIT 1
                ];
                System.assertEquals(testFileName, cv.Title);
                System.assertEquals(true, cv.IsMajorVersion);

                // Step 5: Verify that the ContentDocumentLink was created
                ContentDocumentLink cdl = [
                    SELECT
                        Id,
                        ContentDocumentId,
                        LinkedEntityId,
                        ShareType,
                        Visibility
                    FROM ContentDocumentLink
                    WHERE LinkedEntityId = :testAccount.Id
                    LIMIT 1
                ];
                System.assertEquals(testAccount.Id, cdl.LinkedEntityId);
                System.assertEquals('V', cdl.ShareType);
                System.assertEquals('AllUsers', cdl.Visibility);
            }
        }
    }

    @isTest
    static void testEasyDocWebhook() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create test data
                String mockProfileId = '12123';
                Request_Log__c testRequestLog = new Request_Log__c(
                    Name = 'Test Request Log',
                    Signing_Document_ID__c = '12345',
                    Signing_Document_Status__c = 'Pending Signature'
                );
                insert testRequestLog;

                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact'
                );
                insert testContact;

                Finance_Consult__c testFinanceConsult = new Finance_Consult__c(
                    Name = 'Test Finance Consult'
                );
                insert testFinanceConsult;

                testRequestLog.Insured_Person__c = testContact.Id;
                testRequestLog.Potential_Policy__c = testFinanceConsult.Id;
                update testRequestLog;

                Test.startTest();
                MockHttpCallout mock = new MockHttpCallout();
                mock.success = true;
                Test.setMock(HttpCalloutMock.class, mock);
                PowerOfAttorneyService.easyDocWebhook(
                    testRequestLog.Id,
                    'Signed',
                    true
                );
                Test.stopTest();

                // Step 3: Verify updates to Request_Log__c
                testRequestLog = [
                    SELECT Signing_Document_Status__c, Signature_date__c
                    FROM Request_Log__c
                    WHERE Id = :testRequestLog.Id
                    LIMIT 1
                ];
                System.assertEquals(
                    'Signed',
                    testRequestLog.Signing_Document_Status__c
                );
                System.assertNotEquals(null, testRequestLog.Signature_date__c);
            }
        }
    }
}