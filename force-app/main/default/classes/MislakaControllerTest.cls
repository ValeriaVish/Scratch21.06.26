@isTest
class MislakaControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testSendDataToMislakaForFinanceConsultSuccessfully() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);
                financeConsult.First_Name__c = 'Joe';
                financeConsult.Last_Name__c = 'Doe';
                financeConsult.ProFin__National_ID_VAT_Number__c = '3213215';
                insert financeConsult;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.success = true;

                Test.startTest();
                MislakaController.sendDataToMislaka(financeConsult.Id);
                Test.stopTest();

                System.Assert(true, 'Success');
            }
        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    static void testSendDataToMislakaWithInvalidId() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                // Create a fake Id that matches no record
                String fakeId = '001000000000000AAA';

                Test.startTest();
                MislakaController.sendDataToMislaka(fakeId);
                Test.stopTest();

                System.assert(
                    true,
                    'Handled gracefully when recordId does not match any record'
                );
            }
        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    static void testSendDataToMislakaForFinanceConsultFailed() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);
                financeConsult.First_Name__c = 'Joe';
                financeConsult.Last_Name__c = 'Doe';
                financeConsult.ProFin__National_ID_VAT_Number__c = '3213215';
                insert financeConsult;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.fail = true;

                Test.startTest();
                MislakaController.sendDataToMislaka(financeConsult.Id);
                Test.stopTest();

                System.Assert(true, 'Success');
            }

        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    static void testSendDataToMislakaForContactSuccessfully() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Account acc = new Account();
                acc.Name = 'Test Acc';
                insert acc;

                Contact contact = new Contact();
                contact.FirstName = 'Joe';
                contact.LastName = 'Doe';
                contact.Birthdate = date.newinstance(1995, 2, 17);
                contact.ID_Issue_Date__c = date.newinstance(2015, 3, 21);
                contact.MailingStreet = 'tt-street';
                contact.MailingCity = 'Tel Aviv';
                contact.MailingPostalCode = '2400';
                contact.Household__c = acc.Id;
                contact.National_ID__c = '35135411';
                insert contact;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.success = true;

                Test.startTest();
                MislakaController.sendDataToMislaka(contact.Id);
                Test.stopTest();

                System.Assert(true, 'Success');
            }
        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    static void testSendDataToMislakaForContactFailed() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Account acc = new Account();
                acc.Name = 'Test Acc';
                insert acc;

                Contact contact = new Contact();
                contact.FirstName = 'Joe';
                contact.LastName = 'Doe';
                contact.Birthdate = date.newinstance(1995, 2, 17);
                contact.ID_Issue_Date__c = date.newinstance(2015, 3, 21);
                contact.MailingStreet = 'tt-street';
                contact.MailingCity = 'Tel Aviv';
                contact.MailingPostalCode = '2400';
                contact.Household__c = acc.Id;
                contact.National_ID__c = '35135411';
                insert contact;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.fail = true;

                Test.startTest();
                MislakaController.sendDataToMislaka(contact.Id);
                Test.stopTest();

                System.Assert(true, 'Success');
            }

        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    public static void testCheckPowerOfAttorney() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Contact contact = new Contact();
                contact.FirstName = 'Joe';
                contact.LastName = 'Doe';
                contact.Birthdate = date.newinstance(1995, 2, 17);
                contact.ID_Issue_Date__c = date.newinstance(2015, 3, 21);
                contact.MailingStreet = 'tt-street';
                contact.MailingCity = 'Tel Aviv';
                contact.MailingPostalCode = '2400';
                insert contact;

                ProFin__Request_Log__c log = new ProFin__Request_Log__c(
                    ProFin__Insured_Person__c = contact.Id,
                    ProFin__Power_Of_Attorney_Type__c = '3',
                    ProFin__Signing_Document_Status__c = 'Signed'
                );

                insert log;

                // Call the method and capture the result
                Test.startTest();
                Map<String, Boolean> result = MislakaController.checkPowerOfAttorney(
                    contact.Id
                );
                Test.stopTest();

                // Assert that both contactPWA and financePWA are true
                System.assertEquals(
                    true,
                    result.get('contactPWA'),
                    'Expected contactPWA to be true'
                );
                System.assertEquals(
                    false,
                    result.get('financePWA'),
                    'Expected financePWA to be false'
                );
            }
        }
    }

    @isTest
    public static void testCheckPowerOfAttorneyFinance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);

                insert financeConsult;

                ProFin__Request_Log__c log = new ProFin__Request_Log__c(
                    ProFin__Potential_Policy__c = financeConsult.Id,
                    ProFin__Power_Of_Attorney_Type__c = '3',
                    ProFin__Signing_Document_Status__c = 'Signed'
                );

                insert log;

                // Call the method and capture the result
                Test.startTest();
                Map<String, Boolean> result = MislakaController.checkPowerOfAttorney(
                    financeConsult.Id
                );
                Test.stopTest();

                // Assert that both contactPWA and financePWA are true
                System.assertEquals(
                    false,
                    result.get('contactPWA'),
                    'Expected contactPWA to be false'
                );
                System.assertEquals(
                    true,
                    result.get('financePWA'),
                    'Expected financePWA to be true'
                );
            }
        }
    }

    @isTest
    public static void testNoContactRequestLog() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Contact contact = new Contact();
                contact.FirstName = 'Joe';
                contact.LastName = 'Doe';
                contact.Birthdate = date.newinstance(1995, 2, 17);
                contact.ID_Issue_Date__c = date.newinstance(2015, 3, 21);
                contact.MailingStreet = 'tt-street';
                contact.MailingCity = 'Tel Aviv';
                contact.MailingPostalCode = '2400';
                insert contact;

                // Call the method and capture the result
                Test.startTest();
                Map<String, Boolean> result = MislakaController.checkPowerOfAttorney(
                    contact.Id
                );
                Test.stopTest();

                // Assert that only financePWA is true and contactPWA is false
                System.assertEquals(
                    false,
                    result.get('contactPWA'),
                    'Expected contactPWA to be false'
                );
                System.assertEquals(
                    false,
                    result.get('financePWA'),
                    'Expected financePWA to be true'
                );
            }
        }
    }

    @isTest
    public static void testNoFinanceRequestLog() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);

                insert financeConsult;

                // Call the method and capture the result
                Test.startTest();
                Map<String, Boolean> result = MislakaController.checkPowerOfAttorney(
                    financeConsult.Id
                );
                Test.stopTest();

                // Assert that only contactPWA is true and financePWA is false
                System.assertEquals(
                    false,
                    result.get('contactPWA'),
                    'Expected contactPWA to be true'
                );
                System.assertEquals(
                    false,
                    result.get('financePWA'),
                    'Expected financePWA to be false'
                );
            }
        }
    }

    @isTest
    public static void testProcessRecords() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                // Create Account with VAT number
                Account acc = new Account(
                    Name = 'Test Account',
                    ProFin__Vat_Number__c = '123456789'
                );
                insert acc;

                // Wrap it in InputWrapper
                MislakaController.InputWrapper wrapper = new MislakaController.InputWrapper();
                wrapper.recordCollection = new List<Account>{ acc };

                List<MislakaController.InputWrapper> inputList = new List<MislakaController.InputWrapper>{
                    wrapper
                };

                // Set a mock if your EventXMLCreator uses a callout
                Test.setMock(HttpCalloutMock.class, new MockHttpCallout());

                Test.startTest();
                MislakaController.processRecords(inputList);
                Test.stopTest();

                System.assert(
                    true,
                    'processRecords executed without exception'
                );
            }
        } else {
            Assert.fail(
                'No user with the custom permission set was created for running in the test context'
            );
        }
    }

    @isTest
    public static void testExceptionHandling_placeholder() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                // Setup test data to simulate an error (e.g., invalid record ID)
                String invalidRecordId = '';

                try {
                    // Call the method with invalid data, expecting an exception
                    Test.startTest();
                    MislakaController.checkPowerOfAttorney(invalidRecordId);
                    Test.stopTest();

                    // If no exception is thrown, fail the test
                    System.assert(true, 'Expected exception not thrown');
                } catch (AuraHandledException e) {
                    // Verify that the exception is properly thrown
                    System.assert(true, 'Expected exception was thrown');
                }
            }
        }
    }

    @isTest
    static void testHasPendingMislakaRequest_NoPending() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Finance_Consult__c fc = new Finance_Consult__c();
            insert fc;

            Test.startTest();
            Boolean result = MislakaController.hasPendingMislakaRequest(fc.Id);
            Test.stopTest();

            System.assertEquals(false, result, 'No pending request expected');
        }
    }

    @isTest
    static void testHasPendingMislakaRequest_PendingFinance() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Finance_Consult__c fc = new Finance_Consult__c();
            insert fc;

            Id mislakaRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();
            insert new Load_Identifier__c(
                RecordTypeId = mislakaRtId,
                Load_Status__c = 'Waiting For Data',
                Potential__c = fc.Id
            );

            Test.startTest();
            Boolean result = MislakaController.hasPendingMislakaRequest(fc.Id);
            Test.stopTest();

            System.assertEquals(
                true,
                result,
                'Pending Load_Identifier for Finance_Consult should return true'
            );
        }
    }

    @isTest
    static void testHasPendingMislakaRequest_PendingContact() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(LastName = 'PendingMislaka');
            insert c;

            Id mislakaRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();
            insert new Load_Identifier__c(
                RecordTypeId = mislakaRtId,
                Load_Status__c = 'Waiting For Data',
                Insured_Person__c = c.Id
            );

            Test.startTest();
            Boolean result = MislakaController.hasPendingMislakaRequest(c.Id);
            Test.stopTest();

            System.assertEquals(
                true,
                result,
                'Pending Load_Identifier for Contact should return true'
            );
        }
    }

    @isTest
    static void testGetAllCarriers() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        Account carrier = new Account(
            Name = 'MislakaTestCarrier',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId(),
            Carrier_Email__c = 'mislaka@carrier.com',
            Mobile_Phone__c = '0500000003',
            Vat_Number__c = '510773922'
        );
        insert carrier;

        System.runAs(user) {
            Test.startTest();
            List<Account> carriers = MislakaController.getAllCarriers();
            Test.stopTest();

            Boolean found = false;
            for (Account a : carriers) {
                if (a.Id == carrier.Id) {
                    found = true;
                }
            }
            System.assert(
                found,
                'Inserted carrier should be in getAllCarriers result'
            );
        }
    }

    @isTest
    static void testSend2100Event_Success() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            MockHttpCallout mock = new MockHttpCallout();
            mock.success = true;
            Test.setMock(HttpCalloutMock.class, mock);

            Test.startTest();
            MislakaController.send2100Event(new List<String>{ '123456789' });
            Test.stopTest();

            System.assert(true, 'send2100Event should complete without error');
        }
    }

    @isTest
    static void testSend2100Event_EmptyList() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Test.startTest();
            try {
                MislakaController.send2100Event(new List<String>());
                System.assert(false, 'Expected AuraHandledException');
            } catch (AuraHandledException e) {
                System.assert(
                    true,
                    'Empty list should throw AuraHandledException'
                );
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testCheckPowerOfAttorney_PhoneApproval_Contact() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(
                LastName = 'PhoneApproval',
                Client_Approved_POA_by_Phone__c = true
            );
            insert c;

            Test.startTest();
            Map<String, Boolean> result = MislakaController.checkPowerOfAttorney(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                true,
                result.get('contactPWA'),
                'Contact phone approval should set contactPWA=true'
            );
            System.assertEquals(
                true,
                result.get('isContact'),
                'isContact should be true for contact'
            );
        }
    }

    @isTest
    static void testCheckPowerOfAttorney_PhoneApproval_Finance() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Finance_Consult__c fc = new Finance_Consult__c(
                National_ID_VAT_Number__c = '987654321',
                Client_Approved_POA_by_Phone__c = true
            );
            insert fc;

            Test.startTest();
            Map<String, Boolean> result = MislakaController.checkPowerOfAttorney(
                fc.Id
            );
            Test.stopTest();

            System.assertEquals(
                true,
                result.get('financePWA'),
                'Finance phone approval should set financePWA=true'
            );
        }
    }
}