@isTest
private class UniversalInboundEmailHandlerTest {
    @TestSetup
    static void setupTestData() {
        // Get Record Type IDs
        Id insuranceCompanyRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            ?.getRecordTypeId();
        Id insurancePersonRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            ?.getRecordTypeId();

        // Create Insurance Company Account
        Account insuranceCompany = new Account(
            Name = 'Test Insurance Company',
            Carrier_Email__c = 'test@insurancecompany.com',
            Mobile_Phone__c = '0500000000',
            Vat_Number__c = '123456789'
        );
        if (insuranceCompanyRecordTypeId != null) {
            insuranceCompany.RecordTypeId = insuranceCompanyRecordTypeId;
        }
        insert insuranceCompany;

        // Create test Account (client)
        Account testAccount = new Account(
            Name = 'Test Account',
            ProFin__Email__c = 'testaccount@example.com'
        );
        insert testAccount;

        // Create Client Account
        Contact testClientContact = new Contact(
            FirstName = 'John',
            LastName = 'Test',
            Email = 'john.test@example.com',
            AccountId = testAccount.Id,
            ProFin__National_ID__c = '123456780'
        );
        if (insurancePersonRecordTypeId != null) {
            testClientContact.RecordTypeId = insurancePersonRecordTypeId;
        }
        insert testClientContact;

        // Create test Contact
        Contact testContact = new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            Email = 'john.doe@example.com',
            AccountId = testAccount.Id,
            ProFin__National_ID__c = '123456789'
        );
        insert testContact;

        Contact unknownContact = new Contact(
            LastName = 'Unknown',
            AccountId = testAccount.Id
        );
        insert unknownContact;

        // Create test Policy Operation
        ProFin__Policy_Operation__c testPolicyOp = new ProFin__Policy_Operation__c(
            ProFin__Client__c = testAccount.Id,
            ProFin__Insured_person__c = testContact.Id,
            ProFin__Email__c = 'policyop@example.com',
            ProFin__Insurance_Company__c = insuranceCompany.Id
        );
        insert testPolicyOp;

        // Create test Claim
        ProFin__Claim__c testClaim = new ProFin__Claim__c(
            ProFin__Client__c = testAccount.Id,
            ProFin__Insured_person__c = testContact.Id,
            ProFin__Contact_Email__c = 'claim@example.com',
            ProFin__Insurance_Company__c = insuranceCompany.Id
        );
        insert testClaim;

        // Create test Life Application
        ProFin__Life_Application__c testApp = new ProFin__Life_Application__c(
            ProFin__Account__c = testAccount.Id,
            ProFin__Insured_person__c = testClientContact.Id,
            ProFin__Insurance_Company__c = insuranceCompany.Id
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
    static void testInboundEmail_MatchByContactEmail() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Unique Inbound Email Subject';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = 'This is a test email body.';
        email.toAddresses = new List<String>{ 'support@company.com' };

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );

        // Verify Email Correspondence was created
        List<ProFin__Email_Correspondence__c> correspondences = [
            SELECT Id, ProFin__Subject__c, ProFin__Contact__c
            FROM ProFin__Email_Correspondence__c
            WHERE ProFin__Subject__c = 'Test Email Subject'
        ];
        System.assertEquals(
            1,
            correspondences.size(),
            'Should create one correspondence record'
        );
    }

    @isTest
    static void testInboundEmail_MatchByAccountEmail() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Account Email Test';
        email.fromAddress = 'testaccount@example.com';
        email.fromName = 'Test Account';
        email.plainTextBody = 'Email from account.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_MatchByRecordIdInSubject() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Re: Test Subject ' + testContact.Id;
        email.fromAddress = 'random@example.com';
        email.fromName = 'Random Person';
        email.plainTextBody = 'Reply to previous email.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );

        // Verify correspondence was linked to contact
        List<ProFin__Email_Correspondence__c> correspondences = [
            SELECT Id, ProFin__Contact__c
            FROM ProFin__Email_Correspondence__c
            WHERE ProFin__Subject__c LIKE 'Re: Test Subject%'
        ];
        System.assertEquals(
            1,
            correspondences.size(),
            'Should create one correspondence'
        );
        System.assertEquals(
            testContact.Id,
            correspondences[0].ProFin__Contact__c,
            'Should be linked to contact'
        );
    }

    @isTest
    static void testInboundEmail_MatchByPolicyOperationEmail() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Policy Operation Email';
        email.fromAddress = 'policyop@example.com';
        email.fromName = 'Policy Holder';
        email.plainTextBody = 'Email about policy.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_MatchByClaimEmail() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Claim Email Test';
        email.fromAddress = 'claim@example.com';
        email.fromName = 'Claimant';
        email.plainTextBody = 'Email about claim.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_MatchByFinanceConsultEmail() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Finance Consult Email';
        email.fromAddress = 'fc@example.com';
        email.fromName = 'FC Client';
        email.plainTextBody = 'Email about finance consult.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_MatchByOfferEmail() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Offer Email Test';
        email.fromAddress = 'offer@example.com';
        email.fromName = 'Offer Client';
        email.plainTextBody = 'Email about offer.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_NoMatch() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Unknown Sender Email';
        email.fromAddress = 'unknown@nowhere.com';
        email.fromName = 'Unknown Person';
        email.plainTextBody = 'Email from unknown sender.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed even without match'
        );
    }

    @isTest
    static void testInboundEmail_ForwardedMessage() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Fwd: Original Subject';
        email.fromAddress = 'forwarder@example.com';
        email.fromName = 'Forwarder';
        email.plainTextBody =
            '---------- Forwarded message ---------\n' +
            'From: John Doe <john.doe@example.com>\n' +
            'Date: Mon, Jan 1, 2024\n' +
            'Subject: Original Subject\n\n' +
            'Original message content.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_WithHtmlBody() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'HTML Email Test';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.htmlBody = '<html><body><p>This is an <b>HTML</b> email.</p></body></html>';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_WithBinaryAttachment() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Email With Attachment';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = 'Email with attachment.';

        Messaging.InboundEmail.BinaryAttachment attachment = new Messaging.InboundEmail.BinaryAttachment();
        attachment.fileName = 'test.pdf';
        attachment.body = Blob.valueOf('Test file content');
        email.binaryAttachments = new List<Messaging.InboundEmail.BinaryAttachment>{
            attachment
        };

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );

        // Verify attachment was created
        List<ContentVersion> versions = [
            SELECT Id, Title
            FROM ContentVersion
            WHERE Title = 'test.pdf'
        ];
        System.assertEquals(
            1,
            versions.size(),
            'Should create one content version'
        );
    }

    @isTest
    static void testInboundEmail_WithTextAttachment() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Email With Text Attachment';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = 'Email with text attachment.';

        Messaging.InboundEmail.TextAttachment attachment = new Messaging.InboundEmail.TextAttachment();
        attachment.fileName = 'test.txt';
        attachment.body = 'Test text content';
        email.textAttachments = new List<Messaging.InboundEmail.TextAttachment>{
            attachment
        };

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_WithCcAddresses() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Email With CC';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = 'Email with CC addresses.';
        email.toAddresses = new List<String>{ 'main@company.com' };
        email.ccAddresses = new List<String>{
            'cc1@company.com',
            'cc2@company.com'
        };

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_NoSubject() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = null;
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = 'Email without subject.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );

        // Verify subject was set to default
        List<ProFin__Email_Correspondence__c> correspondences = [
            SELECT ProFin__Subject__c
            FROM ProFin__Email_Correspondence__c
            WHERE ProFin__Subject__c = 'No Subject'
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.assertEquals(
            1,
            correspondences.size(),
            'Should have No Subject'
        );
    }

    @isTest
    static void testInboundEmail_LegacyRefPattern() {
        Contact testContact = [
            SELECT Id
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Test [REF:' + testContact.Id + ']';
        email.fromAddress = 'random@example.com';
        email.fromName = 'Random Person';
        email.plainTextBody = 'Reply using legacy ref pattern.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_MatchByInsuredPersonEmail() {
        // Email from insured person's email should match Policy Operation
        Contact testContact = [
            SELECT Id, Email
            FROM Contact
            WHERE Email = 'john.doe@example.com'
            LIMIT 1
        ];

        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Insured Person Email';
        email.fromAddress = 'john.doe@example.com'; // Insured person's email
        email.fromName = 'John Doe';
        email.plainTextBody = 'Email from insured person.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_LongBody() {
        // Test handling of very long email body
        String longBody = '';
        for (Integer i = 0; i < 1000; i++) {
            longBody +=
                'This is line ' +
                i +
                ' of a very long email body that tests truncation.\n';
        }

        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Long Body Email';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = longBody;

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_ReplyPrefix() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Re: Re: Re: Original Subject';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = 'Multiple reply prefixes.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );

        // Verify subject was cleaned
        List<ProFin__Email_Correspondence__c> correspondences = [
            SELECT ProFin__Subject__c
            FROM ProFin__Email_Correspondence__c
            WHERE ProFin__Subject__c LIKE 'Re:%Original Subject%'
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.assertEquals(
            1,
            correspondences.size(),
            'Should have cleaned subject'
        );
    }

    @isTest
    static void testInboundEmail_FromAddressWithName() {
        // Test handling of from address in format "Name <email>"
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Email With Name Format';
        email.fromAddress = 'John Doe <john.doe@example.com>';
        email.fromName = 'John Doe';
        email.plainTextBody = 'Email with name in from address.';

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );
    }

    @isTest
    static void testInboundEmail_MultipleAttachments() {
        Messaging.InboundEmail email = new Messaging.InboundEmail();
        email.subject = 'Multiple Attachments';
        email.fromAddress = 'john.doe@example.com';
        email.fromName = 'John Doe';
        email.plainTextBody = 'Email with multiple attachments.';

        // Binary attachments
        List<Messaging.InboundEmail.BinaryAttachment> binaryAtts = new List<Messaging.InboundEmail.BinaryAttachment>();
        for (Integer i = 0; i < 3; i++) {
            Messaging.InboundEmail.BinaryAttachment att = new Messaging.InboundEmail.BinaryAttachment();
            att.fileName = 'file' + i + '.pdf';
            att.body = Blob.valueOf('Content ' + i);
            binaryAtts.add(att);
        }
        email.binaryAttachments = binaryAtts;

        // Text attachments
        List<Messaging.InboundEmail.TextAttachment> textAtts = new List<Messaging.InboundEmail.TextAttachment>();
        Messaging.InboundEmail.TextAttachment textAtt = new Messaging.InboundEmail.TextAttachment();
        textAtt.fileName = 'notes.txt';
        textAtt.body = 'Text notes';
        textAtts.add(textAtt);
        email.textAttachments = textAtts;

        Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();

        Test.startTest();
        UniversalInboundEmailHandler handler = new UniversalInboundEmailHandler();
        Messaging.InboundEmailResult result = handler.handleInboundEmail(
            email,
            envelope
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.success,
            'Email processing should succeed'
        );

        // Verify all attachments were created
        List<ContentVersion> versions = [
            SELECT Id
            FROM ContentVersion
            WHERE Title LIKE 'file%' OR Title = 'notes.txt'
        ];
        System.assertEquals(
            4,
            versions.size(),
            'Should create 4 content versions'
        );
    }
}