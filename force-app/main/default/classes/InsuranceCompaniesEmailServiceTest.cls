@isTest
private class InsuranceCompaniesEmailServiceTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testHandleInboundEmailFinance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'test carrier',
                Carrier_Email__c = 'from@gmail.com',
                Mobile_Phone__c = '0500000000',
                Vat_Number__c = '123456789',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    National_ID_VAT_Number__c = '123456',
                    cPanel_Email__c = 'client@example.com'
                );
                insert financeConsult;

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId();

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'test log',
                    RecordTypeId = logRecordTypeId,
                    Potential__c = financeConsult.Id,
                    Load_Status__c = 'Processing'
                );
                insert log;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{
                    'client@example.com'
                };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'from@gmail.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }

        }
    }

    @isTest
    static void testHandleInboundEmailContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'test carrier',
                Carrier_Email__c = 'from@gmail.com',
                Mobile_Phone__c = '0500000000',
                Vat_Number__c = '123456789',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Contact client = new Contact(
                    FirstName = 'client',
                    LastName = 'test',
                    cPanel_Email__c = 'client@example.com'
                );
                insert client;

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId();

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'test log',
                    RecordTypeId = logRecordTypeId,
                    Insured_Person__c = client.Id,
                    Load_Status__c = 'Processing'
                );
                insert log;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{
                    'client@example.com'
                };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'from@gmail.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }

        }
    }

    @isTest
    static void testHandleInboundEmailWithoutLog() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'test carrier',
                Carrier_Email__c = 'from@gmail.com',
                Mobile_Phone__c = '0500000000',
                Vat_Number__c = '123456789',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Contact client = new Contact(
                    FirstName = 'client',
                    LastName = 'test',
                    cPanel_Email__c = 'client@example.com'
                );
                insert client;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{
                    'client@example.com'
                };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'from@gmail.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testHandleInboundEmailWithoutCarrier() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Contact client = new Contact(
                    FirstName = 'client',
                    LastName = 'test',
                    cPanel_Email__c = 'client@example.com'
                );
                insert client;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{
                    'client@example.com'
                };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'from@gmail.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testHandleInboundEmailWithEmptySenderEmail() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Contact client = new Contact(
                    FirstName = 'client',
                    LastName = 'test',
                    cPanel_Email__c = 'client@example.com'
                );
                insert client;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{
                    'client@example.com'
                };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = '';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testHandleInboundEmailWithEmptyReceiveEmail() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Contact client = new Contact(
                    FirstName = 'client',
                    LastName = 'test',
                    cPanel_Email__c = 'client@example.com'
                );
                insert client;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'reply@example.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testHandleInboundEmailWrongCarrierEmail() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'test carrier',
                Carrier_Email__c = 'wrong@gmail.com',
                Mobile_Phone__c = '0500000000',
                Vat_Number__c = '123456789',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    National_ID_VAT_Number__c = '123456',
                    cPanel_Email__c = 'client@example.com'
                );
                insert financeConsult;

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId();

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'test log',
                    RecordTypeId = logRecordTypeId,
                    Potential__c = financeConsult.Id,
                    Load_Status__c = 'Processing'
                );
                insert log;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{
                    'client@example.com'
                };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'from@gmail.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }

        }
    }

    @isTest
    static void testHandleInboundEmailWrongClientEmail() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'test carrier',
                Carrier_Email__c = 'from@gmail.com',
                Mobile_Phone__c = '0500000000',
                Vat_Number__c = '123456789',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    National_ID_VAT_Number__c = '123456',
                    cPanel_Email__c = 'client@example.com'
                );
                insert financeConsult;

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId();

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'test log',
                    RecordTypeId = logRecordTypeId,
                    Potential__c = financeConsult.Id,
                    Load_Status__c = 'Processing'
                );
                insert log;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{ 'wrong@example.com' };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'from@gmail.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }

        }
    }

    @isTest
    static void testHandleInboundEmail_BinaryAttachment() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'test carrier binary',
                Carrier_Email__c = 'carrier@binarytest.com',
                Mobile_Phone__c = '0500000001',
                Vat_Number__c = '987654321',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Contact client = new Contact(
                    FirstName = 'binary',
                    LastName = 'client',
                    cPanel_Email__c = 'c.binary@example.com'
                );
                insert client;

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId();

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'binary log',
                    RecordTypeId = logRecordTypeId,
                    Insured_Person__c = client.Id,
                    Load_Status__c = 'Waiting For Data'
                );
                insert log;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Policy Files';
                testEmail.plainTextBody = 'Attached PDF';
                testEmail.toAddresses = new List<String>{
                    'c.binary@example.com'
                };

                // Binary PDF attachment
                Messaging.InboundEmail.BinaryAttachment pdfAttachment = new Messaging.InboundEmail.BinaryAttachment();
                pdfAttachment.fileName = 'policy.pdf';
                pdfAttachment.body = Blob.valueOf('PDF content');

                // Binary image attachment (should be skipped)
                Messaging.InboundEmail.BinaryAttachment imgAttachment = new Messaging.InboundEmail.BinaryAttachment();
                imgAttachment.fileName = 'screenshot.png';
                imgAttachment.body = Blob.valueOf('fake image data');

                testEmail.binaryAttachments = new List<Messaging.InboundEmail.BinaryAttachment>{
                    pdfAttachment,
                    imgAttachment
                };

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'carrier@binarytest.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testHandleInboundEmail_Finance_WithRelatedContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'carrier for finance linked',
                Carrier_Email__c = 'carrier@finlinked.com',
                Mobile_Phone__c = '0500000002',
                Vat_Number__c = '111222333',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Contact linkedContact = new Contact(
                    FirstName = 'Linked',
                    LastName = 'Contact'
                );
                insert linkedContact;

                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    National_ID_VAT_Number__c = '112233',
                    cPanel_Email__c = 'fc.finlinked@example.com',
                    Insured_Person__c = linkedContact.Id
                );
                insert financeConsult;

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId();

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'finance linked log',
                    RecordTypeId = logRecordTypeId,
                    Potential__c = financeConsult.Id,
                    Load_Status__c = 'Waiting For Data'
                );
                insert log;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Finance Policy';
                testEmail.plainTextBody = 'Finance body';
                testEmail.toAddresses = new List<String>{
                    'fc.finlinked@example.com'
                };

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'carrier@finlinked.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, testEnvelope);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testHandleInboundEmailWithException() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier = new Account(
                Name = 'test carrier',
                Carrier_Email__c = 'from@gmail.com',
                Mobile_Phone__c = '0500000000',
                Vat_Number__c = '123456789',
                RecordTypeId = carrierRecordTypeId
            );
            insert carrier;

            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    National_ID_VAT_Number__c = '123456',
                    cPanel_Email__c = 'client@example.com'
                );
                insert financeConsult;

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Insurance_Companies')
                    .getRecordTypeId();

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'test log',
                    RecordTypeId = logRecordTypeId,
                    Potential__c = financeConsult.Id,
                    Load_Status__c = 'Processing'
                );
                insert log;

                Messaging.InboundEmail testEmail = new Messaging.InboundEmail();
                testEmail.subject = 'Re: 123456';
                testEmail.plainTextBody = 'Test body Info';
                testEmail.inReplyTo = 'reply@example.com';
                testEmail.toAddresses = new List<String>{ 'wrong@example.com' };

                Messaging.InboundEmail.TextAttachment testAttachment = new Messaging.InboundEmail.TextAttachment();
                testAttachment.fileName = 'TestFile.txt';
                testAttachment.body = 'Test attachment content';

                List<Messaging.InboundEmail.TextAttachment> testAttachments = new List<Messaging.InboundEmail.TextAttachment>();
                testAttachments.add(testAttachment);
                testEmail.textAttachments = testAttachments;

                Messaging.InboundEnvelope testEnvelope = new Messaging.InboundEnvelope();
                testEnvelope.fromAddress = 'from@gmail.com';

                Test.startTest();
                InsuranceCompaniesEmailService emailService = new InsuranceCompaniesEmailService();
                emailService.handleInboundEmail(testEmail, null);
                Test.stopTest();
            }

        }
    }
}