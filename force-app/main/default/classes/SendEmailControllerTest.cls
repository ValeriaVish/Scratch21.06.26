@isTest
private class SendEmailControllerTest {
    @TestSetup
    static void setupTestData() {
        // Create Insurance Company Account (required for Life Application)
        Id insuranceCompanyRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            ?.getRecordTypeId();
        Account insuranceCompany = new Account(
            Name = 'Test Insurance Company',
            ProFin__Carrier_Email__c = 'test@test.com',
            ProFin__Vat_Number__c = '200'
        );
        // Skip Insurance_Companies record type — validation rule in newcom blocks it
        // insuranceCompany.RecordTypeId = insuranceCompanyRecordTypeId;
        try {
            if (insuranceCompanyRecordTypeId != null) {
                insuranceCompany.RecordTypeId = insuranceCompanyRecordTypeId;
            }
            insert insuranceCompany;
        } catch (DmlException e) {
            // Validation rule blocks Insurance Companies creation; use plain Account
            insuranceCompany = new Account(Name = 'Test Insurance Company');
            insert insuranceCompany;
        }

        // Create test Account with LastName (required field)
        Account testAccount = new Account(
            Name = 'Test Account',
            ProFin__Email__c = 'testaccount@example.com'
        );
        insert testAccount;

        Id insuredPersonRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            ?.getRecordTypeId();

        // Create test Contact
        Contact testContact = new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            Email = 'john.doe@example.com',
            AccountId = testAccount.Id,
            ProFin__National_ID__c = '123456789'
        );

        if (insuredPersonRecordTypeId != null) {
            testContact.RecordTypeId = insuredPersonRecordTypeId;
        }
        insert testContact;

        // Create Unknown Contact for inbound email handling
        Contact unknownContact = new Contact(
            LastName = 'Unknown',
            AccountId = testAccount.Id
        );
        insert unknownContact;

        // Create test Policy Operation
        ProFin__Policy_Operation__c testPolicyOp = new ProFin__Policy_Operation__c(
            ProFin__Client__c = testAccount.Id,
            ProFin__Insured_person__c = testContact.Id,
            ProFin__Email__c = 'policyop@example.com'
        );
        insert testPolicyOp;

        // Create test Claim
        ProFin__Claim__c testClaim = new ProFin__Claim__c(
            ProFin__Client__c = testAccount.Id,
            ProFin__Insured_person__c = testContact.Id,
            ProFin__Contact_Email__c = 'claim@example.com'
        );
        insert testClaim;

        // Create test Life Application with Insurance Company (required field)
        ProFin__Life_Application__c testApp = new ProFin__Life_Application__c(
            ProFin__Account__c = testAccount.Id,
            ProFin__Insured_person__c = testContact.Id,
            ProFin__Insurance_Company__c = insuranceCompany.Id,
            ProFin__Sub_Status__c = 'New'
        );
        insert testApp;

        // Create test Finance Consult
        ProFin__Finance_Consult__c testFC = new ProFin__Finance_Consult__c(
            ProFin__Client__c = testAccount.Id,
            ProFin__Email__c = 'fc@example.com'
        );
        insert testFC;

        // Create test Offer
        ProFin__Offer__c testOffer = new ProFin__Offer__c(
            ProFin__Email__c = 'offer@example.com'
        );
        insert testOffer;

        // Create test Email Correspondence
        ProFin__Email_Correspondence__c testCorrespondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Test Email Subject',
            ProFin__Body__c = 'Test email body content',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__From_Address__c = 'sender@example.com',
            ProFin__From_Name__c = 'Test Sender',
            ProFin__Account__c = testAccount.Id,
            ProFin__Contact__c = testContact.Id
        );
        insert testCorrespondence;
    }

    @isTest
    static void testGetEmailDefaults_Contact() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testContact.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, defaults, 'Defaults should not be null');
        System.assertEquals(
            'john.doe@example.com',
            defaults.toAddress,
            'To address should match contact email'
        );
        System.assertEquals(
            'John Doe ת.ז 123456789',
            defaults.defaultSubject,
            'Subject should be FirstName LastName ת.ז NationalID'
        );
        System.assertNotEquals(
            null,
            defaults.fromAddresses,
            'From addresses should not be null'
        );
    }

    @isTest
    static void testGetEmailDefaults_Account() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testAccount.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, defaults, 'Defaults should not be null');
        System.assertEquals(
            'testaccount@example.com',
            defaults.toAddress,
            'To address should match account email'
        );
    }

    @isTest
    static void testGetEmailDefaults_PolicyOperation() {
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testPO.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, defaults, 'Defaults should not be null');
        System.assertEquals(
            'john.doe@example.com',
            defaults.toAddress,
            'To address should match insured person email'
        );
    }

    @isTest
    static void testGetEmailDefaults_Claim() {
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testClaim.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, defaults, 'Defaults should not be null');
    }

    @isTest
    static void testGetEmailDefaults_LifeApplication() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testApp.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, defaults, 'Defaults should not be null');
    }

    @isTest
    static void testGetEmailDefaults_FinanceConsult() {
        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testFC.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, defaults, 'Defaults should not be null');
        System.assertEquals(
            'fc@example.com',
            defaults.toAddress,
            'To address should match FC email'
        );
    }

    @isTest
    static void testGetEmailDefaults_Offer() {
        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testOffer.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, defaults, 'Defaults should not be null');
        System.assertEquals(
            'offer@example.com',
            defaults.toAddress,
            'To address should match offer email'
        );
    }

    @isTest
    static void testGetEmailDefaults_NullRecordId() {
        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            null
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            defaults,
            'Defaults should not be null even with null recordId'
        );
        System.assertNotEquals(
            null,
            defaults.fromAddresses,
            'From addresses should still be populated'
        );
    }

    @isTest
    static void testGetAvailableFromAddresses() {
        Test.startTest();
        List<SendEmailController.FromAddressOption> addresses = SendEmailController.getAvailableFromAddresses();
        Test.stopTest();

        System.assertNotEquals(
            null,
            addresses,
            'Addresses list should not be null'
        );
        System.assert(
            addresses.size() >= 1,
            'Should have at least the current user address'
        );
    }

    @isTest
    static void testGetUsers() {
        Test.startTest();
        List<User> users = SendEmailController.getUsers();
        Test.stopTest();

        System.assertNotEquals(null, users, 'Users list should not be null');
    }

    @isTest
    static void testGetEmailHistory_Contact() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        // Create correspondence linked to contact
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Contact Email Test',
            ProFin__Body__c = 'Test body',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Contact__c = testContact.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testContact.Id,
            10
        );
        Test.stopTest();

        System.assertNotEquals(null, history, 'History should not be null');
    }

    @isTest
    static void testGetEmailHistory_Account() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testAccount.Id,
            10
        );
        Test.stopTest();

        System.assertNotEquals(null, history, 'History should not be null');
    }

    @isTest
    static void testGetEmailHistory_LifeApplication() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        // Create correspondence linked to application
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Application Email Test',
            ProFin__Body__c = 'Test body for application',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Outbound',
            ProFin__Application__c = testApp.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testApp.Id,
            10
        );
        Test.stopTest();

        System.assertNotEquals(null, history, 'History should not be null');
        System.assert(history.size() > 0, 'Should have at least one email');
    }

    @isTest
    static void testGetEmailHistory_NullRecordId() {
        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            null,
            10
        );
        Test.stopTest();

        System.assertNotEquals(null, history, 'History should not be null');
        System.assertEquals(
            0,
            history.size(),
            'History should be empty for null recordId'
        );
    }

    @isTest
    static void testGetEmailsForTask() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];

        // Create Task linked to correspondence
        Task testTask = new Task(
            Subject = 'Test Task',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForTask(
            testTask.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, emails, 'Emails list should not be null');
        System.assertEquals(1, emails.size(), 'Should have one linked email');
    }

    @isTest
    static void testGetEmailsForTask_NoLinkedEmail() {
        // Create Task without linked correspondence
        Task testTask = new Task(
            Subject = 'Test Task No Email',
            Status = 'Open',
            Priority = 'Normal'
        );
        insert testTask;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForTask(
            testTask.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, emails, 'Emails list should not be null');
        System.assertEquals(0, emails.size(), 'Should have no linked emails');
    }

    @isTest
    static void testGetUnrespondedEmails() {
        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            '30days',
            'all',
            null,
            'inbound'
        );
        Test.stopTest();

        System.assertNotEquals(null, emails, 'Emails list should not be null');
    }

    @isTest
    static void testGetUnrespondedEmails_WithFilters() {
        Test.startTest();

        // Test with today filter
        List<SendEmailController.UnrespondedEmailWrapper> todayEmails = SendEmailController.getUnrespondedEmails(
            'today',
            'all',
            null,
            'inbound'
        );
        System.assertNotEquals(
            null,
            todayEmails,
            'Today emails should not be null'
        );

        // Test with 7 days filter
        List<SendEmailController.UnrespondedEmailWrapper> weekEmails = SendEmailController.getUnrespondedEmails(
            '7days',
            'Contact',
            '',
            'inbound'
        );
        System.assertNotEquals(
            null,
            weekEmails,
            'Week emails should not be null'
        );

        // Test with object filter
        List<SendEmailController.UnrespondedEmailWrapper> accountEmails = SendEmailController.getUnrespondedEmails(
            '30days',
            'Account',
            null,
            'inbound'
        );
        System.assertNotEquals(
            null,
            accountEmails,
            'Account emails should not be null'
        );

        // Test with from address filter - single address
        List<SendEmailController.UnrespondedEmailWrapper> filteredEmails = SendEmailController.getUnrespondedEmails(
            'all',
            'all',
            'sender@example.com',
            'inbound'
        );
        System.assertNotEquals(
            null,
            filteredEmails,
            'Filtered emails should not be null'
        );

        // Test with from address filter - multiple addresses
        List<SendEmailController.UnrespondedEmailWrapper> multiFilteredEmails = SendEmailController.getUnrespondedEmails(
            'all',
            'all',
            'sender@example.com,other@example.com',
            'inbound'
        );
        System.assertNotEquals(
            null,
            multiFilteredEmails,
            'Multi-filtered emails should not be null'
        );

        // Test with from address filter - addresses with spaces
        List<SendEmailController.UnrespondedEmailWrapper> spacedFilteredEmails = SendEmailController.getUnrespondedEmails(
            'all',
            'all',
            ' sender@example.com , other@example.com ',
            'inbound'
        );
        System.assertNotEquals(
            null,
            spacedFilteredEmails,
            'Spaced filtered emails should not be null'
        );

        Test.stopTest();
    }

    @isTest
    static void testGetUnrespondedEmails_AllObjectFilters() {
        Test.startTest();

        SendEmailController.getUnrespondedEmails(
            '30days',
            'Finance_Consult',
            null,
            'inbound'
        );
        SendEmailController.getUnrespondedEmails(
            '30days',
            'Policy_Operation',
            null,
            'inbound'
        );
        SendEmailController.getUnrespondedEmails(
            '30days',
            'Offer',
            null,
            'inbound'
        );
        SendEmailController.getUnrespondedEmails(
            '30days',
            'Claim',
            null,
            'inbound'
        );
        SendEmailController.getUnrespondedEmails(
            '30days',
            'Life_Application',
            null,
            'inbound'
        );

        Test.stopTest();
    }

    @isTest
    static void testCreateTaskFromEmail() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];

        Test.startTest();
        Id taskId = SendEmailController.createTaskFromEmail(
            correspondence.Id,
            UserInfo.getUserId()
        );
        Test.stopTest();

        System.assertNotEquals(null, taskId, 'Task ID should not be null');

        Task createdTask = [
            SELECT Subject, ProFin__Email_Correspondence__c
            FROM Task
            WHERE Id = :taskId
        ];
        System.assertEquals(
            'Incoming Email',
            createdTask.Subject,
            'Task subject should be Incoming Email'
        );
        System.assertEquals(
            correspondence.Id,
            createdTask.ProFin__Email_Correspondence__c,
            'Task should be linked to correspondence'
        );
    }

    @isTest
    static void testCreateTaskFromEmail_NullAssignee() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];

        Test.startTest();
        Id taskId = SendEmailController.createTaskFromEmail(
            correspondence.Id,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, taskId, 'Task ID should not be null');

        Task createdTask = [SELECT OwnerId FROM Task WHERE Id = :taskId];
        System.assertEquals(
            UserInfo.getUserId(),
            createdTask.OwnerId,
            'Task should be assigned to current user'
        );
    }

    @isTest
    static void testCreateTaskFromEmail_NullId() {
        Test.startTest();
        try {
            SendEmailController.createTaskFromEmail(null, UserInfo.getUserId());
            System.assert(false, 'Should have thrown exception');
        } catch (AuraHandledException e) {
            // Exception was thrown as expected
            System.assert(true, 'AuraHandledException was thrown as expected');
        }
        Test.stopTest();
    }

    @isTest
    static void testLinkEmailToRecord_Application() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testApp.Id,
            'ProFin__Life_Application__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Application__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testApp.Id,
            updated.ProFin__Application__c,
            'Correspondence should be linked to application'
        );
    }

    @isTest
    static void testLinkEmailToRecordWithNotes_Application() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.linkEmailToRecordWithNotes(
            correspondence.Id,
            testApp.Id,
            'ProFin__Life_Application__c',
            'My linking notes'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Application__c, ProFin__Notes__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testApp.Id,
            updated.ProFin__Application__c,
            'Correspondence should be linked to application'
        );
        System.assertEquals(
            'My linking notes',
            updated.ProFin__Notes__c,
            'Notes should be saved on the email correspondence record'
        );
    }

    @isTest
    static void testLinkEmailToRecord_Claim() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testClaim.Id,
            'ProFin__Claim__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Claim__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testClaim.Id,
            updated.ProFin__Claim__c,
            'Correspondence should be linked to claim'
        );
    }

    @isTest
    static void testLinkEmailToRecord_PolicyOperation() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testPO.Id,
            'ProFin__Policy_Operation__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Policy_Operation__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testPO.Id,
            updated.ProFin__Policy_Operation__c,
            'Correspondence should be linked to policy operation'
        );
    }

    @isTest
    static void testLinkEmailToRecord_Contact() {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Link Test',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound'
        );
        insert correspondence;

        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testContact.Id,
            'Contact'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Contact__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testContact.Id,
            updated.ProFin__Contact__c,
            'Correspondence should be linked to contact'
        );
    }

    @isTest
    static void testLinkEmailToRecord_Account() {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Link Test Account',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound'
        );
        insert correspondence;

        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testAccount.Id,
            'Account'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Account__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testAccount.Id,
            updated.ProFin__Account__c,
            'Correspondence should be linked to account'
        );
    }

    @isTest
    static void testLinkEmailToRecord_FinanceConsult() {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Link Test FC',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound'
        );
        insert correspondence;

        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testFC.Id,
            'ProFin__Finance_Consult__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Finance_Consult__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testFC.Id,
            updated.ProFin__Finance_Consult__c,
            'Correspondence should be linked to finance consult'
        );
    }

    @isTest
    static void testLinkEmailToRecord_Offer() {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Link Test Offer',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound'
        );
        insert correspondence;

        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testOffer.Id,
            'ProFin__Offer__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Offer__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testOffer.Id,
            updated.ProFin__Offer__c,
            'Correspondence should be linked to offer'
        );
    }

    @isTest
    static void testLinkFilesToRecord_CreatesAndDedupes() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        ContentVersion cv1 = new ContentVersion(
            Title = 'LinkFiles1',
            PathOnClient = 'LinkFiles1.txt',
            VersionData = Blob.valueOf('one'),
            IsMajorVersion = true
        );
        ContentVersion cv2 = new ContentVersion(
            Title = 'LinkFiles2',
            PathOnClient = 'LinkFiles2.txt',
            VersionData = Blob.valueOf('two'),
            IsMajorVersion = true
        );
        insert new List<ContentVersion>{ cv1, cv2 };

        List<ContentVersion> inserted = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id IN :new List<Id>{ cv1.Id, cv2.Id }
        ];
        List<Id> docIds = new List<Id>();
        for (ContentVersion v : inserted) {
            docIds.add(v.ContentDocumentId);
        }

        // Bypass the household-cascade trigger; that flow is covered elsewhere
        // and depends on Household__c access that USER_MODE blocks for test users.
        ContentDocumentLinkTriggerHandler.byPassTrigger = true;

        Test.startTest();
        Integer createdFirst = SendEmailController.linkFilesToRecord(
            docIds,
            testContact.Id
        );
        Integer createdSecond = SendEmailController.linkFilesToRecord(
            docIds,
            testContact.Id
        );
        Test.stopTest();

        System.assertEquals(2, createdFirst, 'Both links should be created');
        System.assertEquals(
            0,
            createdSecond,
            'Repeat call should skip existing links'
        );

        Integer linkCount = [
            SELECT COUNT()
            FROM ContentDocumentLink
            WHERE
                LinkedEntityId = :testContact.Id
                AND ContentDocumentId IN :docIds
        ];
        System.assertEquals(
            2,
            linkCount,
            'Exactly two ContentDocumentLink rows should exist for the contact'
        );
    }

    @isTest
    static void testLinkFilesToRecord_MissingParams() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        try {
            SendEmailController.linkFilesToRecord(null, testContact.Id);
            System.assert(false, 'Should have thrown for null doc list');
        } catch (AuraHandledException e) {
            System.assert(true);
        }

        try {
            SendEmailController.linkFilesToRecord(
                new List<Id>(),
                testContact.Id
            );
            System.assert(false, 'Should have thrown for empty doc list');
        } catch (AuraHandledException e) {
            System.assert(true);
        }
        Test.stopTest();
    }

    @isTest
    static void testSearchRecordsForLinking_Application() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'Test',
            'ProFin__Life_Application__c'
        );
        Test.stopTest();

        System.assertNotEquals(null, results, 'Results should not be null');
    }

    @isTest
    static void testSearchRecordsForLinking_Claim() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'Test',
            'ProFin__Claim__c'
        );
        Test.stopTest();

        System.assertNotEquals(null, results, 'Results should not be null');
    }

    @isTest
    static void testSearchRecordsForLinking_PolicyOperation() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'Test',
            'ProFin__Policy_Operation__c'
        );
        Test.stopTest();

        System.assertNotEquals(null, results, 'Results should not be null');
    }

    @isTest
    static void testSearchRecordsForLinking_Contact() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'John',
            'Contact'
        );
        Test.stopTest();

        System.assertNotEquals(null, results, 'Results should not be null');
    }

    @isTest
    static void testSearchRecordsForLinking_ShortSearchTerm() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'A',
            'Contact'
        );
        Test.stopTest();

        System.assertNotEquals(null, results, 'Results should not be null');
        System.assertEquals(
            0,
            results.size(),
            'Should return empty for short search term'
        );
    }

    @isTest
    static void testUpdateEmailFromTask() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Task testTask = new Task(
            Subject = 'Test Task',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = testApp.Id;
        req.whoId = testContact.Id;
        req.emailCorrespondenceId = correspondence.Id;
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Application__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testApp.Id,
            updated.ProFin__Application__c,
            'Correspondence should be linked to application'
        );
    }

    @isTest
    static void testUpdateEmailFromTask_WithoutCorrespondenceId() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        Task testTask = new Task(
            Subject = 'Test Task',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = testAccount.Id;
        req.whoId = null;
        req.emailCorrespondenceId = null; // Not provided - should look up from Task
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Account__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testAccount.Id,
            updated.ProFin__Account__c,
            'Correspondence should be linked to account'
        );
    }

    @isTest
    static void testSendEmail_BasicFromContact() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null, // cc
            null, // bcc
            'Test Subject',
            'Plain text body',
            false, // isHtml
            null, // orgWideEmailAddressId
            null, // contentDocumentIds
            null // inReplyToId
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            emailMessageId,
            'Should return EmailMessage Id'
        );

        EmailMessage em = [
            SELECT Subject, ToAddress, Incoming, Status
            FROM EmailMessage
            WHERE Id = :emailMessageId
        ];
        System.assertEquals(false, em.Incoming, 'Should be outbound');
        System.assertEquals('3', em.Status, 'Status should be sent');

        // Verify Email Correspondence was also created
        List<ProFin__Email_Correspondence__c> corrs = [
            SELECT ProFin__Direction__c, ProFin__Contact__c
            FROM ProFin__Email_Correspondence__c
            WHERE
                ProFin__Direction__c = 'Outbound'
                AND ProFin__Subject__c = 'Test Subject'
        ];
        System.assert(
            !corrs.isEmpty(),
            'Outbound correspondence should be created'
        );
    }

    @isTest
    static void testSendEmail_HtmlBodyWithCcBcc() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testAccount.Id,
            'recipient@example.com',
            'cc@example.com',
            'bcc@example.com',
            'HTML Email Test',
            '<p>Hello <strong>World</strong></p>',
            true, // isHtml
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
        EmailMessage em = [
            SELECT HtmlBody, CcAddress, BccAddress
            FROM EmailMessage
            WHERE Id = :emailMessageId
        ];
        System.assert(
            em.HtmlBody.contains('<p>Hello'),
            'HTML body should be preserved'
        );
        System.assertEquals('cc@example.com', em.CcAddress);
        System.assertEquals('bcc@example.com', em.BccAddress);
    }

    @isTest
    static void testSendEmail_FromPolicyOperation() {
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testPO.Id,
            'recipient@example.com',
            null,
            null,
            'PO Email Test',
            'Body text',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);

        // Verify correspondence linked to Policy Operation
        List<ProFin__Email_Correspondence__c> corrs = [
            SELECT ProFin__Policy_Operation__c
            FROM ProFin__Email_Correspondence__c
            WHERE
                ProFin__Direction__c = 'Outbound'
                AND ProFin__Subject__c = 'PO Email Test'
        ];
        System.assert(!corrs.isEmpty(), 'Correspondence should exist');
        System.assertEquals(
            testPO.Id,
            corrs[0].ProFin__Policy_Operation__c,
            'Should be linked to Policy Operation'
        );
    }

    @isTest
    static void testSendEmail_FromClaim() {
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testClaim.Id,
            'recipient@example.com',
            null,
            null,
            'Claim Email Test',
            'Body',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_FromLifeApplication() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testApp.Id,
            'recipient@example.com',
            null,
            null,
            'App Email Test',
            'Body',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_FromFinanceConsult() {
        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testFC.Id,
            'recipient@example.com',
            null,
            null,
            'FC Email Test',
            'Body',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_FromOffer() {
        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testOffer.Id,
            'recipient@example.com',
            null,
            null,
            'Offer Email Test',
            'Body',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_WithInReplyToId() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];
        ProFin__Email_Correspondence__c inboundEmail = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Re: Test Subject',
            'Reply body',
            false,
            null,
            null,
            inboundEmail.Id // inReplyToId
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);

        // Verify In_Reply_To is set on correspondence
        List<ProFin__Email_Correspondence__c> corrs = [
            SELECT ProFin__In_Reply_To__c
            FROM ProFin__Email_Correspondence__c
            WHERE
                ProFin__Direction__c = 'Outbound'
                AND ProFin__Subject__c LIKE '%Test Subject%'
        ];
        System.assert(!corrs.isEmpty());
        System.assertEquals(
            inboundEmail.Id,
            corrs[0].ProFin__In_Reply_To__c,
            'In Reply To should be set'
        );
    }

    @isTest
    static void testSendEmail_WithAttachments() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        // Create a ContentDocument via ContentVersion
        ContentVersion cv = new ContentVersion(
            Title = 'TestAttachment',
            PathOnClient = 'TestAttachment.txt',
            VersionData = Blob.valueOf('Test file content'),
            IsMajorVersion = true
        );
        insert cv;

        ContentVersion insertedCV = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ];
        List<Id> contentDocumentIds = new List<Id>{
            insertedCV.ContentDocumentId
        };

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Email With Attachment',
            'See attached',
            false,
            null,
            contentDocumentIds,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);

        // Verify ContentDocumentLinks were created
        List<ContentDocumentLink> links = [
            SELECT LinkedEntityId
            FROM ContentDocumentLink
            WHERE ContentDocumentId = :insertedCV.ContentDocumentId
        ];
        System.assert(
            links.size() >= 2,
            'Should have links to EmailMessage and Correspondence'
        );
    }

    // -------- sendEmail Validation Error Tests --------

    @isTest
    static void testSendEmail_BlankToAddress() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            SendEmailController.sendEmail(
                testContact.Id,
                '',
                null,
                null,
                'Subject',
                'Body',
                false,
                null,
                null,
                null
            );
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(
            exceptionThrown,
            'AuraHandledException should be thrown for blank toAddress'
        );
    }

    @isTest
    static void testSendEmail_BlankSubject() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            SendEmailController.sendEmail(
                testContact.Id,
                'valid@example.com',
                null,
                null,
                '',
                'Body',
                false,
                null,
                null,
                null
            );
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(
            exceptionThrown,
            'AuraHandledException should be thrown for blank subject'
        );
    }

    @isTest
    static void testSendEmail_InvalidEmailFormat() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            SendEmailController.sendEmail(
                testContact.Id,
                'not-an-email',
                null,
                null,
                'Subject',
                'Body',
                false,
                null,
                null,
                null
            );
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(
            exceptionThrown,
            'AuraHandledException should be thrown for invalid email format'
        );
    }

    @isTest
    static void testSendEmail_FailedSendReturnsNullAndCreatesNoRecords() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        // Simulate the platform send failing (e.g. unverified sender domain).
        // The controller must NOT create phantom EmailMessage / correspondence
        // "Sent" records and must return null so the LWC shows an error toast
        // instead of a false success.
        SendEmailController.simulateSendFailureForTest = true;

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Failed Send Subject',
            'Body that never leaves the org',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertEquals(
            null,
            emailMessageId,
            'A failed send must return null, not a phantom EmailMessage Id'
        );

        List<EmailMessage> ems = [
            SELECT Id
            FROM EmailMessage
            WHERE Subject = 'Failed Send Subject'
        ];
        System.assertEquals(
            0,
            ems.size(),
            'No EmailMessage should be created when the send fails'
        );

        List<ProFin__Email_Correspondence__c> corrs = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            WHERE ProFin__Subject__c = 'Failed Send Subject'
        ];
        System.assertEquals(
            0,
            corrs.size(),
            'No outbound correspondence should be created when the send fails'
        );
    }

    // -------- getEmailHistory Additional Object Type Tests --------

    @isTest
    static void testGetEmailHistory_PolicyOperation() {
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'PO History Test',
            ProFin__Body__c = '<p>HTML body for history</p>',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Outbound',
            ProFin__Policy_Operation__c = testPO.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testPO.Id,
            10
        );
        Test.stopTest();

        System.assert(
            !history.isEmpty(),
            'Should have history for Policy Operation'
        );
        System.assertNotEquals(
            null,
            history[0].bodyPreview,
            'Body preview should be generated'
        );
    }

    @isTest
    static void testGetEmailHistory_Claim() {
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Claim History Test',
            ProFin__Body__c = 'Short body',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Claim__c = testClaim.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testClaim.Id,
            10
        );
        Test.stopTest();

        System.assert(!history.isEmpty(), 'Should have history for Claim');
    }

    @isTest
    static void testGetEmailHistory_FinanceConsult() {
        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'FC History Test',
            ProFin__Body__c = 'Test body',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Finance_Consult__c = testFC.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testFC.Id,
            10
        );
        Test.stopTest();

        System.assert(
            !history.isEmpty(),
            'Should have history for Finance Consult'
        );
    }

    @isTest
    static void testGetEmailHistory_Offer() {
        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Offer History Test',
            ProFin__Body__c = 'Test body',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Outbound',
            ProFin__Offer__c = testOffer.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testOffer.Id,
            10
        );
        Test.stopTest();

        System.assert(!history.isEmpty(), 'Should have history for Offer');
    }

    @isTest
    static void testGetEmailHistory_DefaultLimit() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        // Pass null limit - should default to 50
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testContact.Id,
            null
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            history,
            'History should not be null with null limit'
        );
    }

    @isTest
    static void testGetEmailHistory_ZeroLimit() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        // Pass 0 limit - should default to 50
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testContact.Id,
            0
        );
        Test.stopTest();

        System.assertNotEquals(
            null,
            history,
            'History should not be null with zero limit'
        );
    }

    @isTest
    static void testGetEmailHistory_LongBodyPreview() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        // Create correspondence with long body to trigger truncation at 150 chars
        String longBody = 'A'.repeat(300);
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Long Body Test',
            ProFin__Body__c = longBody,
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Contact__c = testContact.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.EmailHistoryWrapper> history = SendEmailController.getEmailHistory(
            testContact.Id,
            10
        );
        Test.stopTest();

        System.assert(!history.isEmpty());
        // Find the one with long body
        for (SendEmailController.EmailHistoryWrapper h : history) {
            if (h.subject == 'Long Body Test') {
                System.assert(
                    h.bodyPreview.endsWith('...'),
                    'Long body should be truncated with ellipsis'
                );
                System.assert(
                    h.bodyPreview.length() <= 154,
                    'Body preview should be ~153 chars (150 + ...)'
                );
            }
        }
    }

    // -------- updateEmailFromTask Additional Branch Tests --------

    @isTest
    static void testUpdateEmailFromTask_ClaimWhatId() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Task testTask = new Task(
            Subject = 'Test Task Claim',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = testClaim.Id;
        req.whoId = testContact.Id;
        req.emailCorrespondenceId = correspondence.Id;
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Claim__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testClaim.Id,
            updated.ProFin__Claim__c,
            'Should be linked to Claim'
        );
    }

    @isTest
    static void testUpdateEmailFromTask_PolicyOperationWhatId() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        Task testTask = new Task(
            Subject = 'Test Task PO',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = testPO.Id;
        req.whoId = null;
        req.emailCorrespondenceId = correspondence.Id;
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Policy_Operation__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testPO.Id,
            updated.ProFin__Policy_Operation__c,
            'Should be linked to Policy Operation'
        );
    }

    @isTest
    static void testUpdateEmailFromTask_FinanceConsultWhatId() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];

        Task testTask = new Task(
            Subject = 'Test Task FC',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = testFC.Id;
        req.whoId = null;
        req.emailCorrespondenceId = correspondence.Id;
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Finance_Consult__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testFC.Id,
            updated.ProFin__Finance_Consult__c,
            'Should be linked to Finance Consult'
        );
    }

    @isTest
    static void testUpdateEmailFromTask_OfferWhatId() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Task testTask = new Task(
            Subject = 'Test Task Offer',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = testOffer.Id;
        req.whoId = null;
        req.emailCorrespondenceId = correspondence.Id;
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Offer__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testOffer.Id,
            updated.ProFin__Offer__c,
            'Should be linked to Offer'
        );
    }

    @isTest
    static void testUpdateEmailFromTask_WhoIdOnly() {
        // Test WhoId (Contact) without WhatId - should set Account from Contact
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'WhoId Only Test',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound'
        );
        insert correspondence;

        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Task testTask = new Task(
            Subject = 'Test Task WhoId',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = null; // No WhatId
        req.whoId = testContact.Id;
        req.emailCorrespondenceId = correspondence.Id;
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Contact__c, ProFin__Account__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testContact.Id,
            updated.ProFin__Contact__c,
            'Should be linked to Contact'
        );
        System.assertNotEquals(
            null,
            updated.ProFin__Account__c,
            'Account should be set from Contact'
        );
    }

    @isTest
    static void testUpdateEmailFromTask_NoLinkedEmail() {
        // Task without Email Correspondence lookup - should return gracefully
        Task testTask = new Task(
            Subject = 'Task No Email Link',
            Status = 'Open',
            Priority = 'Normal'
        );
        insert testTask;

        List<SendEmailController.TaskUpdateRequest> requests = new List<SendEmailController.TaskUpdateRequest>();
        SendEmailController.TaskUpdateRequest req = new SendEmailController.TaskUpdateRequest();
        req.taskId = testTask.Id;
        req.whatId = null;
        req.whoId = null;
        req.emailCorrespondenceId = null;
        requests.add(req);

        Test.startTest();
        SendEmailController.updateEmailFromTask(requests);
        Test.stopTest();

        // Should complete without error
        System.assert(
            true,
            'Should handle gracefully when no email correspondence linked'
        );
    }

    // -------- linkEmailToRecord Error/Edge Case Tests --------

    @isTest
    static void testLinkEmailToRecord_NullParams() {
        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            SendEmailController.linkEmailToRecord(null, null, null);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(
            exceptionThrown,
            'AuraHandledException should be thrown for null params'
        );
    }

    @isTest
    static void testLinkEmailToRecord_BlankObjectType() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        Test.startTest();
        try {
            SendEmailController.linkEmailToRecord(
                correspondence.Id,
                testAccount.Id,
                ''
            );
            System.assert(false, 'Should have thrown exception');
        } catch (AuraHandledException e) {
            System.assert(true, 'Exception thrown for blank objectType');
        }
        Test.stopTest();
    }

    // -------- getUnrespondedEmails - Forwarded Email Tests --------

    @isTest
    static void testGetUnrespondedEmails_ForwardedEmail() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c fwdEmail = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Fwd: Original Subject',
            ProFin__Body__c = 'From: Original Sender <original@example.com>\nSome forwarded content',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__From_Address__c = 'forwarder@example.com',
            ProFin__Account__c = testAccount.Id
        );
        insert fwdEmail;

        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            'today',
            'all',
            null,
            'inbound'
        );
        Test.stopTest();

        // Find the forwarded email in results
        Boolean foundForwarded = false;
        for (SendEmailController.UnrespondedEmailWrapper wrapper : emails) {
            if (wrapper.subject == 'Fwd: Original Subject') {
                foundForwarded = true;
                System.assertEquals(
                    true,
                    wrapper.isForwarded,
                    'Should be detected as forwarded'
                );
                System.assertNotEquals(
                    null,
                    wrapper.originalSender,
                    'Should extract original sender'
                );
            }
        }
    }

    @isTest
    static void testGetUnrespondedEmails_FwPrefix() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c fwEmail = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Fw: Another Forward',
            ProFin__Body__c = 'No From header in body',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__From_Address__c = 'test@example.com',
            ProFin__Account__c = testAccount.Id
        );
        insert fwEmail;

        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            'today',
            'all',
            null,
            'inbound'
        );
        Test.stopTest();

        System.assertNotEquals(null, emails);
    }

    // -------- getUnrespondedEmails - Emails WITH Tasks (exclusion) --------

    @isTest
    static void testGetUnrespondedEmails_ExcludesEmailsWithTasks() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        // Create an inbound email
        ProFin__Email_Correspondence__c emailWithTask = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Should Be Excluded',
            ProFin__Body__c = 'This email has a task',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__From_Address__c = 'excludetest@example.com',
            ProFin__Account__c = testAccount.Id
        );
        insert emailWithTask;

        // Create a Task linked to it
        Task linkedTask = new Task(
            Subject = 'Linked Task',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = emailWithTask.Id
        );
        insert linkedTask;

        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            'today',
            'all',
            null,
            'inbound'
        );
        Test.stopTest();

        // Verify the email with a task is excluded
        for (SendEmailController.UnrespondedEmailWrapper wrapper : emails) {
            System.assertNotEquals(
                'Should Be Excluded',
                wrapper.subject,
                'Email with linked Task should be excluded from unresponded list'
            );
        }
    }

    // -------- getUnrespondedEmails - Related Record Priority Tests --------

    @isTest
    static void testGetUnrespondedEmails_RelatedToFinanceConsult() {
        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c fcEmail = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'FC Related Email',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Finance_Consult__c = testFC.Id
        );
        insert fcEmail;

        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            'today',
            'Finance_Consult',
            null,
            'inbound'
        );
        Test.stopTest();

        System.assertNotEquals(null, emails);
    }

    @isTest
    static void testGetUnrespondedEmails_RelatedToOffer() {
        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        ProFin__Email_Correspondence__c offerEmail = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Offer Related Email',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Offer__c = testOffer.Id
        );
        insert offerEmail;

        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            'today',
            'Offer',
            null,
            'inbound'
        );
        Test.stopTest();

        System.assertNotEquals(null, emails);
    }

    @isTest
    static void testGetUnrespondedEmails_RelatedToApplication() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c appEmail = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'App Related Email',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Application__c = testApp.Id
        );
        insert appEmail;

        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            'today',
            'Life_Application',
            null,
            'inbound'
        );
        Test.stopTest();

        System.assertNotEquals(null, emails);
    }

    // -------- searchRecordsForLinking Additional Tests --------

    @isTest
    static void testSearchRecordsForLinking_NullSearchTerm() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            null,
            'Contact'
        );
        Test.stopTest();

        System.assertEquals(
            0,
            results.size(),
            'Should return empty for null search term'
        );
    }

    @isTest
    static void testSearchRecordsForLinking_UnsupportedObjectType() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'Test',
            'CampaignMember'
        );
        Test.stopTest();

        System.assertEquals(
            0,
            results.size(),
            'Should return empty for unsupported object type'
        );
    }

    // -------- getEmailDefaults Edge Cases --------

    @isTest
    static void testGetEmailDefaults_ClaimWithInsuredPersonEmail() {
        // Verify Claim uses insured person email over contact email
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testClaim.Id
        );
        Test.stopTest();

        // Insured person has email, so it should be used
        System.assertEquals(
            'john.doe@example.com',
            defaults.toAddress,
            'Should use insured person email for Claim'
        );
        System.assertNotEquals(
            null,
            defaults.defaultSubject,
            'Should build subject from insured person'
        );
    }

    @isTest
    static void testGetEmailDefaults_LifeApplicationWithInsuredPerson() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testApp.Id
        );
        Test.stopTest();

        System.assertEquals(
            'john.doe@example.com',
            defaults.toAddress,
            'Should use insured person email for Life Application'
        );
        System.assertNotEquals(
            null,
            defaults.relatedContactId,
            'Should have related contact ID set'
        );
        System.assertNotEquals(
            null,
            defaults.relatedAccountId,
            'Should have related account ID set'
        );
    }

    @isTest
    static void testGetEmailDefaults_PolicyOperationWithInsuredPerson() {
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        Test.startTest();
        SendEmailController.EmailDefaults defaults = SendEmailController.getEmailDefaults(
            testPO.Id
        );
        Test.stopTest();

        System.assertEquals(
            'john.doe@example.com',
            defaults.toAddress,
            'Should use insured person email for Policy Operation'
        );
        System.assertNotEquals(
            null,
            defaults.defaultSubject,
            'Should build subject from insured person'
        );
        System.assertNotEquals(
            null,
            defaults.relatedContactName,
            'Should have related contact name set'
        );
    }

    // -------- getEmailsForTask - Body Preview Edge Cases --------

    @isTest
    static void testGetEmailsForTask_LongBody() {
        // Create correspondence with long body
        String longBody = 'B'.repeat(200);
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Long Body Task Email',
            ProFin__Body__c = longBody,
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__From_Address__c = 'test@example.com'
        );
        insert correspondence;

        Task testTask = new Task(
            Subject = 'Task Long Body',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForTask(
            testTask.Id
        );
        Test.stopTest();

        System.assertEquals(1, emails.size());
        System.assert(
            emails[0].bodyPreview.endsWith('...'),
            'Body preview should be truncated at 100 chars'
        );
    }

    @isTest
    static void testGetEmailsForTask_WithRelatedRecords() {
        // Test related record priority in TaskEmailWrapper
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Related Records Test',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Application__c = testApp.Id,
            ProFin__Account__c = testAccount.Id,
            ProFin__Contact__c = testContact.Id
        );
        insert correspondence;

        Task testTask = new Task(
            Subject = 'Task Related',
            Status = 'Open',
            Priority = 'Normal',
            ProFin__Email_Correspondence__c = correspondence.Id
        );
        insert testTask;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForTask(
            testTask.Id
        );
        Test.stopTest();

        System.assertEquals(1, emails.size());
        // Application takes priority over Contact and Account
        System.assertEquals(
            testApp.Id,
            emails[0].relatedRecordId,
            'Application should take priority as related record'
        );
    }

    @isTest
    static void testGetEmailsForTask_NullTaskId() {
        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForTask(
            null
        );
        Test.stopTest();

        System.assertEquals(
            0,
            emails.size(),
            'Should return empty for null taskId'
        );
    }

    // -------- cleanSubjectForSending Coverage (tested via sendEmail) --------

    @isTest
    static void testSendEmail_SubjectWithRePrefix() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Re: Previous Conversation',
            'Reply content',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_SubjectWithFwdPrefix() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Fwd: Forwarded Message',
            'Forwarded content',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_SubjectWithSalesforceId() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        // Subject that contains a Salesforce-style ID to trigger cleanup regex
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Some Subject 001000000000001',
            'Body content',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_SubjectWithRefTag() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Some Subject [REF:001000000000001]',
            'Body content',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    @isTest
    static void testSendEmail_MultipleRePrefix() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            null,
            null,
            'Re: Re: Re: Nested Reply',
            'Body',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    // -------- parseEmailAddresses coverage via sendEmail with semicolons --------

    @isTest
    static void testSendEmail_MultipleToAddressesSemicolon() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            testContact.Id,
            'recipient@example.com',
            'cc1@example.com;cc2@example.com', // semicolon-separated CC
            'bcc1@example.com,bcc2@example.com', // comma-separated BCC
            'Multi Recipient Test',
            'Body',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, emailMessageId);
    }

    // -------- createEmailMessageRecord - Unknown Contact Branch --------

    @isTest
    static void testSendEmail_ContactNamedUnknown() {
        // Tests the branch where Contact Name is 'Unknown' — code should skip creating
        // the manual EmailMessageRelation (c.Name != 'Unknown' check)
        Contact unknownContact = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Unknown'
            LIMIT 1
        ];
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        // Create a Policy Operation pointing to the Unknown contact
        ProFin__Policy_Operation__c po = new ProFin__Policy_Operation__c(
            ProFin__Client__c = testAccount.Id,
            ProFin__Insured_person__c = unknownContact.Id,
            ProFin__Email__c = 'test@example.com'
        );
        insert po;

        Test.startTest();
        Id emailMessageId = SendEmailController.sendEmail(
            po.Id,
            'recipient@example.com',
            null,
            null,
            'Unknown Contact Test',
            'Body',
            false,
            null,
            null,
            null
        );
        Test.stopTest();

        // Main assertion: email sent successfully despite Unknown contact
        System.assertNotEquals(
            null,
            emailMessageId,
            'Email should be sent successfully'
        );

        // Verify correspondence was created and linked
        List<ProFin__Email_Correspondence__c> corrs = [
            SELECT ProFin__Policy_Operation__c, ProFin__Contact__c
            FROM ProFin__Email_Correspondence__c
            WHERE
                ProFin__Direction__c = 'Outbound'
                AND ProFin__Subject__c = 'Unknown Contact Test'
        ];
        System.assert(!corrs.isEmpty(), 'Correspondence should be created');
        System.assertEquals(
            po.Id,
            corrs[0].ProFin__Policy_Operation__c,
            'Should link to Policy Operation'
        );
    }

    // -------- getEmailsForRecord - All Object Types --------

    @isTest
    static void testGetEmailsForRecord_Claim() {
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Claim Record Email',
            ProFin__Body__c = 'Test body for claim',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Claim__c = testClaim.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForRecord(
            testClaim.Id,
            'ProFin__Claim__c'
        );
        Test.stopTest();

        System.assert(!emails.isEmpty(), 'Should return emails for Claim');
        System.assertEquals(
            testClaim.Id,
            emails[0].relatedRecordId,
            'Related record should be the Claim'
        );
    }

    @isTest
    static void testGetEmailsForRecord_PolicyOperation() {
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'PO Record Email',
            ProFin__Body__c = 'Test body for policy operation',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Outbound',
            ProFin__Policy_Operation__c = testPO.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForRecord(
            testPO.Id,
            'ProFin__Policy_Operation__c'
        );
        Test.stopTest();

        System.assert(
            !emails.isEmpty(),
            'Should return emails for Policy Operation'
        );
    }

    @isTest
    static void testGetEmailsForRecord_Contact() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Contact Record Email',
            ProFin__Body__c = 'Test body for contact',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Contact__c = testContact.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForRecord(
            testContact.Id,
            'Contact'
        );
        Test.stopTest();

        System.assert(!emails.isEmpty(), 'Should return emails for Contact');
    }

    @isTest
    static void testGetEmailsForRecord_UnsupportedObjectType() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForRecord(
            testAccount.Id,
            'Account'
        );
        Test.stopTest();

        System.assertEquals(
            0,
            emails.size(),
            'Should return empty for unsupported object type'
        );
    }

    @isTest
    static void testGetEmailsForRecord_NullParams() {
        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails1 = SendEmailController.getEmailsForRecord(
            null,
            'Contact'
        );
        List<SendEmailController.TaskEmailWrapper> emails2 = SendEmailController.getEmailsForRecord(
            [SELECT Id FROM Contact LIMIT 1].Id,
            null
        );
        List<SendEmailController.TaskEmailWrapper> emails3 = SendEmailController.getEmailsForRecord(
            null,
            null
        );
        Test.stopTest();

        System.assertEquals(
            0,
            emails1.size(),
            'Should return empty for null recordId'
        );
        System.assertEquals(
            0,
            emails2.size(),
            'Should return empty for null objectType'
        );
        System.assertEquals(
            0,
            emails3.size(),
            'Should return empty for both null'
        );
    }

    // -------- unlinkEmailFromRecord Tests --------

    @isTest
    static void testUnlinkEmailFromRecord_Application() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Unlink Test App',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Application__c = testApp.Id
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.unlinkEmailFromRecord(
            correspondence.Id,
            'ProFin__Life_Application__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Application__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            null,
            updated.ProFin__Application__c,
            'Application should be unlinked'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_Claim() {
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Unlink Test Claim',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Claim__c = testClaim.Id
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.unlinkEmailFromRecord(
            correspondence.Id,
            'ProFin__Claim__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Claim__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            null,
            updated.ProFin__Claim__c,
            'Claim should be unlinked'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_PolicyOperation() {
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Unlink Test PO',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Policy_Operation__c = testPO.Id
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.unlinkEmailFromRecord(
            correspondence.Id,
            'ProFin__Policy_Operation__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Policy_Operation__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            null,
            updated.ProFin__Policy_Operation__c,
            'Policy Operation should be unlinked'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_Contact() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Unlink Test Contact',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Contact__c = testContact.Id
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.unlinkEmailFromRecord(correspondence.Id, 'Contact');
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Contact__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            null,
            updated.ProFin__Contact__c,
            'Contact should be unlinked'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_Account() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Unlink Test Account',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Account__c = testAccount.Id
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.unlinkEmailFromRecord(correspondence.Id, 'Account');
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Account__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            null,
            updated.ProFin__Account__c,
            'Account should be unlinked'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_FinanceConsult() {
        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Unlink Test FC',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Finance_Consult__c = testFC.Id
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.unlinkEmailFromRecord(
            correspondence.Id,
            'ProFin__Finance_Consult__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Finance_Consult__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            null,
            updated.ProFin__Finance_Consult__c,
            'Finance Consult should be unlinked'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_Offer() {
        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Unlink Test Offer',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Offer__c = testOffer.Id
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.unlinkEmailFromRecord(
            correspondence.Id,
            'ProFin__Offer__c'
        );
        Test.stopTest();

        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Offer__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            null,
            updated.ProFin__Offer__c,
            'Offer should be unlinked'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_NullParams() {
        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            SendEmailController.unlinkEmailFromRecord(null, 'Contact');
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(
            exceptionThrown,
            'Should throw exception for null emailCorrespondenceId'
        );
    }

    @isTest
    static void testUnlinkEmailFromRecord_BlankObjectType() {
        ProFin__Email_Correspondence__c correspondence = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            LIMIT 1
        ];

        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            SendEmailController.unlinkEmailFromRecord(correspondence.Id, '');
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(
            exceptionThrown,
            'Should throw exception for blank objectType'
        );
    }

    // -------- getEmailLinkedRecords Tests --------

    @isTest
    static void testGetEmailLinkedRecords_AllLinks() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];
        ProFin__Claim__c testClaim = [SELECT Id FROM ProFin__Claim__c LIMIT 1];
        ProFin__Policy_Operation__c testPO = [
            SELECT Id
            FROM ProFin__Policy_Operation__c
            LIMIT 1
        ];
        ProFin__Finance_Consult__c testFC = [
            SELECT Id
            FROM ProFin__Finance_Consult__c
            LIMIT 1
        ];
        ProFin__Offer__c testOffer = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        // Populate Offer.Client/Insured_Person so the
        // Email_Correspondence_Update_Account_Contact_From_Offer flow does NOT
        // null out Account__c/Contact__c on the EC (which would drop those
        // two from the linked-records result). Offer.Client__c requires a
        // Household-type Account per validation rule.
        Id householdRTId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            ?.getRecordTypeId();
        Account household = new Account(Name = 'Linked Records Household');
        if (householdRTId != null) {
            household.RecordTypeId = householdRTId;
        }
        insert household;
        testOffer.ProFin__Client__c = household.Id;
        testOffer.ProFin__Insured_Person__c = testContact.Id;
        update testOffer;

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'All Links Test',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Account__c = testAccount.Id,
            ProFin__Contact__c = testContact.Id,
            ProFin__Application__c = testApp.Id,
            ProFin__Claim__c = testClaim.Id,
            ProFin__Policy_Operation__c = testPO.Id,
            ProFin__Finance_Consult__c = testFC.Id,
            ProFin__Offer__c = testOffer.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.LinkedRecordWrapper> links = SendEmailController.getEmailLinkedRecords(
            correspondence.Id
        );
        Test.stopTest();

        System.assertEquals(
            7,
            links.size(),
            'Should return all 7 linked records'
        );

        // Verify each type is present
        Set<String> objectTypes = new Set<String>();
        for (SendEmailController.LinkedRecordWrapper link : links) {
            objectTypes.add(link.objectType);
        }
        System.assert(
            objectTypes.contains('ProFin__Life_Application__c'),
            'Should include Application'
        );
        System.assert(
            objectTypes.contains('ProFin__Claim__c'),
            'Should include Claim'
        );
        System.assert(
            objectTypes.contains('ProFin__Policy_Operation__c'),
            'Should include Policy Operation'
        );
        System.assert(
            objectTypes.contains('Contact'),
            'Should include Contact'
        );
        System.assert(
            objectTypes.contains('Account'),
            'Should include Account'
        );
        System.assert(
            objectTypes.contains('ProFin__Finance_Consult__c'),
            'Should include Finance Consult'
        );
        System.assert(
            objectTypes.contains('ProFin__Offer__c'),
            'Should include Offer'
        );
    }

    @isTest
    static void testGetEmailLinkedRecords_NoLinks() {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'No Links Test',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound'
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.LinkedRecordWrapper> links = SendEmailController.getEmailLinkedRecords(
            correspondence.Id
        );
        Test.stopTest();

        System.assertEquals(
            0,
            links.size(),
            'Should return empty list when no links'
        );
    }

    @isTest
    static void testGetEmailLinkedRecords_NullId() {
        Test.startTest();
        List<SendEmailController.LinkedRecordWrapper> links = SendEmailController.getEmailLinkedRecords(
            null
        );
        Test.stopTest();

        System.assertEquals(
            0,
            links.size(),
            'Should return empty list for null Id'
        );
    }

    // -------- dismissEmail Additional Tests --------

    @isTest
    static void testDismissEmail_NullId() {
        Test.startTest();
        Boolean exceptionThrown = false;
        try {
            SendEmailController.dismissEmail(null, 'test@example.com');
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(
            exceptionThrown,
            'Should throw exception for null emailCorrespondenceId'
        );
    }

    @isTest
    static void testDismissEmail_VerifyFieldUpdate() {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Dismiss Verify Test',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Dismissed__c = false
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.dismissEmail(
            correspondence.Id,
            'inbox@example.com'
        );
        Test.stopTest();

        Integer dismissalCount = [
            SELECT COUNT()
            FROM Email_Dismissal__c
            WHERE
                Email_Correspondence__c = :correspondence.Id
                AND Mailbox_Address__c = 'inbox@example.com'
        ];
        System.assertEquals(
            1,
            dismissalCount,
            'Dismissal junction record should be created for the mailbox'
        );
    }

    // -------- getEmailsForRecord with Attachments --------

    @isTest
    static void testGetEmailsForRecord_WithAttachment() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Email With Attachment Record Test',
            ProFin__Body__c = 'Test body',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Application__c = testApp.Id
        );
        insert correspondence;

        // Create attachment
        ContentVersion cv = new ContentVersion(
            Title = 'TestFile',
            PathOnClient = 'TestFile.txt',
            VersionData = Blob.valueOf('Test content'),
            IsMajorVersion = true
        );
        insert cv;

        ContentVersion insertedCV = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ];

        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = insertedCV.ContentDocumentId,
            LinkedEntityId = correspondence.Id,
            ShareType = 'V'
        );
        insert cdl;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForRecord(
            testApp.Id,
            'ProFin__Life_Application__c'
        );
        Test.stopTest();

        System.assert(!emails.isEmpty(), 'Should return email');
        System.assertEquals(
            true,
            emails[0].hasAttachment,
            'Should detect attachment'
        );
    }

    // -------- updateAssociatedEmailMessage - fromAddress fallback path --------

    @isTest
    static void testLinkEmailToRecord_TriggersEmailMessageUpdateByFromAddress() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        // Create an inbound EmailMessage with a specific from address but different subject
        EmailMessage em = new EmailMessage();
        em.Subject = 'Different Subject For FromAddress Match';
        em.FromAddress = 'unique-sender@example.com';
        em.ToAddress = 'recipient@example.com';
        em.Incoming = true;
        em.Status = '0';
        em.MessageDate = Datetime.now();
        insert em;

        // Create correspondence with matching from address but different subject
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Completely Different Subject',
            ProFin__Body__c = 'Test',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__From_Address__c = 'unique-sender@example.com'
        );
        insert correspondence;

        Test.startTest();
        SendEmailController.linkEmailToRecord(
            correspondence.Id,
            testContact.Id,
            'Contact'
        );
        Test.stopTest();

        // Verify correspondence was linked
        ProFin__Email_Correspondence__c updated = [
            SELECT ProFin__Contact__c, ProFin__Account__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :correspondence.Id
        ];
        System.assertEquals(
            testContact.Id,
            updated.ProFin__Contact__c,
            'Should be linked to contact'
        );
    }

    // -------- getEmailsForRecord with long body --------

    @isTest
    static void testGetEmailsForRecord_LongBodyPreview() {
        ProFin__Life_Application__c testApp = [
            SELECT Id
            FROM ProFin__Life_Application__c
            LIMIT 1
        ];

        String longBody = 'X'.repeat(200);
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Long Body Record Email',
            ProFin__Body__c = longBody,
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__Application__c = testApp.Id
        );
        insert correspondence;

        Test.startTest();
        List<SendEmailController.TaskEmailWrapper> emails = SendEmailController.getEmailsForRecord(
            testApp.Id,
            'ProFin__Life_Application__c'
        );
        Test.stopTest();

        System.assert(!emails.isEmpty(), 'Should return email');
        System.assert(
            emails[0].bodyPreview.endsWith('...'),
            'Body preview should be truncated'
        );
        System.assert(
            emails[0].bodyPreview.length() <= 104,
            'Body preview should be ~103 chars (100 + ...)'
        );
    }

    // -------- getUnrespondedEmails - Dismissed emails exclusion --------

    @isTest
    static void testGetUnrespondedEmails_ExcludesDismissed() {
        Account testAccount = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Account'
            LIMIT 1
        ];

        // Create a dismissed email
        ProFin__Email_Correspondence__c dismissedEmail = new ProFin__Email_Correspondence__c(
            ProFin__Subject__c = 'Should Be Excluded Dismissed',
            ProFin__Body__c = 'This email is dismissed',
            ProFin__Date__c = Date.today(),
            ProFin__Direction__c = 'Inbound',
            ProFin__From_Address__c = 'dismissed@example.com',
            ProFin__Account__c = testAccount.Id,
            ProFin__Dismissed__c = true
        );
        insert dismissedEmail;

        Test.startTest();
        List<SendEmailController.UnrespondedEmailWrapper> emails = SendEmailController.getUnrespondedEmails(
            'today',
            'all',
            null,
            'inbound'
        );
        Test.stopTest();

        // Verify the dismissed email is excluded
        for (SendEmailController.UnrespondedEmailWrapper wrapper : emails) {
            System.assertNotEquals(
                'Should Be Excluded Dismissed',
                wrapper.subject,
                'Dismissed email should be excluded from unresponded list'
            );
        }
    }

    // -------- searchRecordsForLinking - Empty/Null Object Type --------

    @isTest
    static void testSearchRecordsForLinking_NullObjectType() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'Test',
            null
        );
        Test.stopTest();

        System.assertEquals(
            0,
            results.size(),
            'Should return empty for null object type'
        );
    }

    @isTest
    static void testSearchRecordsForLinking_BlankObjectType() {
        Test.startTest();
        List<SendEmailController.RecordSearchResult> results = SendEmailController.searchRecordsForLinking(
            'Test',
            ''
        );
        Test.stopTest();

        System.assertEquals(
            0,
            results.size(),
            'Should return empty for blank object type'
        );
    }
}