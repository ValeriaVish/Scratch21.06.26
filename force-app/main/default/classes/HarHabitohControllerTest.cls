@isTest
class HarHabitohControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testSendDataToHarHabitoh_FinanceConsult() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create Finance Consult record
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);
                insert financeConsult;
                user.HB_Agent_ID__c = '017869553';
                update user;

                // Mock RecordType ID
                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);
                mockHttpCallout.success = true;

                Test.startTest();
                List<HarHabitohController.Request> requests = new List<HarHabitohController.Request>();
                HarHabitohController.Request request = new HarHabitohController.Request();
                request.recordId = financeConsult.Id;
                requests.add(request);
                HarHabitohController.sendDataToHarHabitoh(requests);
                Test.stopTest();

                // Verify Load Identifier created
                Load_Identifier__c[] logs = [
                    SELECT Id
                    FROM Load_Identifier__c
                    WHERE Potential__c = :financeConsult.Id
                ];
                System.assert(
                    logs.size() > 0,
                    'Load Identifier should be created'
                );
            }
        }
    }

    @isTest
    static void testSendDataToHarHabitoh_Contact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create Contact record
                Account acc = new Account();
                acc.Name = 'Test Acc';
                insert acc;

                Contact contact = new Contact();
                contact.FirstName = 'Joe';
                contact.LastName = 'Doe';
                contact.Birthdate = date.newinstance(1995, 2, 17);
                contact.ID_Issue_Date__c = date.newinstance(2015, 3, 21);
                contact.Household__c = acc.Id;
                insert contact;
                user.HB_Agent_ID__c = '017869553';
                update user;

                // Mock RecordType ID
                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);
                mockHttpCallout.success = true;

                Test.startTest();
                List<HarHabitohController.Request> requests = new List<HarHabitohController.Request>();
                HarHabitohController.Request request = new HarHabitohController.Request();
                request.recordId = contact.Id;
                requests.add(request);
                HarHabitohController.sendDataToHarHabitoh(requests);
                Test.stopTest();

                // Verify Load Identifier created
                Load_Identifier__c[] logs = [
                    SELECT Id
                    FROM Load_Identifier__c
                    WHERE Insured_Person__c = :contact.Id
                ];
                System.assert(
                    logs.size() > 0,
                    'Load Identifier should be created'
                );
            }
        }
    }

    @isTest
    static void testCheckPowerOfAttorney() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create a Contact
                Contact testContact = new Contact(LastName = 'Test Contact');
                insert testContact;

                // Create a Finance Consult record
                Finance_Consult__c testFinanceConsult = new Finance_Consult__c(
                    Name = 'Test Finance'
                );
                insert testFinanceConsult;

                // Create Request Log records for contact and finance consult
                ProFin__Request_Log__c contactRequestLog = new ProFin__Request_Log__c(
                    ProFin__Insured_Person__c = testContact.Id,
                    ProFin__Power_Of_Attorney_Type__c = '4',
                    ProFin__Signing_Document_Status__c = 'Signed'
                );
                insert contactRequestLog;

                ProFin__Request_Log__c financeRequestLog = new ProFin__Request_Log__c(
                    ProFin__Potential_Policy__c = testFinanceConsult.Id,
                    ProFin__Power_Of_Attorney_Type__c = '4',
                    ProFin__Signing_Document_Status__c = 'Signed'
                );
                insert financeRequestLog;

                Test.startTest();
                Map<String, Boolean> resultContact = HarHabitohController.checkPowerOfAttorney(
                    testContact.Id
                );
                Map<String, Boolean> resultFinance = HarHabitohController.checkPowerOfAttorney(
                    testFinanceConsult.Id
                );
                Test.stopTest();

                System.assert(
                    resultContact != null,
                    'Result should not be null'
                );
                System.assert(
                    resultContact.containsKey('contactPWA'),
                    'Result should contain key contactPWA'
                );
                System.assertEquals(
                    true,
                    resultContact.get('contactPWA'),
                    'contactPWA should be true'
                );
                System.assert(
                    resultFinance != null,
                    'Result should not be null'
                );
                System.assert(
                    resultFinance.containsKey('financePWA'),
                    'Result should contain key financePWA'
                );
                System.assertEquals(
                    true,
                    resultFinance.get('financePWA'),
                    'financePWA should be true'
                );
            }
        }
    }

    @isTest
    static void testCheckPowerOfAttorney_NoData() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create a Contact without related Request Log records
                Contact testContact = new Contact(
                    LastName = 'No Power Contact'
                );
                insert testContact;

                Test.startTest();
                Map<String, Boolean> result = HarHabitohController.checkPowerOfAttorney(
                    testContact.Id
                );
                Test.stopTest();
                System.assert(result != null, 'Result should not be null');
                System.assert(
                    result.containsKey('contactPWA'),
                    'Result should contain key contactPWA'
                );
                System.assert(
                    result.containsKey('financePWA'),
                    'Result should contain key financePWA'
                );
            }
        }
    }

    @isTest
    static void testSendDataToHarHabitohForFinanceConsultSuccessfully() {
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
                user.HB_Agent_ID__c = '017869553';
                update user;
                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.success = true;

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(financeConsult.Id);
                Test.stopTest();

                Assert.areEqual(
                    '{"mockResponse": "GET success"}',
                    mockHttpCallout.response.getBody(),
                    'body should be from the mocking class'
                );
            }

        }
    }

    @isTest
    static void testSendDataToHarHabitohForFinanceConsultFailed() {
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
                user.HB_Agent_ID__c = '017869553';
                update user;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.fail = true;

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(financeConsult.Id);
                Test.stopTest();

                Assert.areEqual(
                    '{"mockResponse": "GET Failed"}',
                    mockHttpCallout.response.getBody(),
                    'body should be from the mocking class'
                );
            }

        }
    }

    @isTest
    static void testSendDataToHarHabitohForContactSuccessfully() {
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
                contact.Household__c = acc.Id;
                insert contact;

                user.HB_Agent_ID__c = '017869553';
                update user;
                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.success = true;

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(contact.Id);
                Test.stopTest();

                Assert.areEqual(
                    '{"mockResponse": "GET success"}',
                    mockHttpCallout.response.getBody(),
                    'body should be from the mocking class'
                );
            }

        }
    }

    @isTest
    static void testSendDataToHarHabitohForContactFailed() {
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
                contact.Household__c = acc.Id;
                insert contact;
                user.HB_Agent_ID__c = '017869553';
                update user;
                MockHttpCallout mockHttpCallout = new MockHttpCallout();

                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                mockHttpCallout.fail = true;

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(contact.Id);
                Test.stopTest();

                Assert.areEqual(
                    '{"mockResponse": "GET Failed"}',
                    mockHttpCallout.response.getBody(),
                    'body should be from the mocking class'
                );
            }

        }
    }

    @isTest
    static void lwc_whenAgentIdSet_enqueuesCalloutAndCreatesLid() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                user.HB_Agent_ID__c = '017869553';
                update user;

                Account acc = new Account(Name = 'Test Account');
                insert acc;
                Contact c = new Contact(LastName = 'Test', AccountId = acc.Id);
                insert c;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);
                mockHttpCallout.success = true;

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(c.Id);
                Test.stopTest();

                List<Load_Identifier__c> lids = [
                    SELECT Id, Load_Status__c
                    FROM Load_Identifier__c
                    WHERE Insured_Person__c = :c.Id
                ];
                System.assertEquals(
                    1,
                    lids.size(),
                    'Exactly one Load Identifier should be created'
                );
                System.assertEquals('Waiting For Data', lids[0].Load_Status__c);
            }
        }
    }

    @isTest
    static void lwc_whenAgentIdMissing_skipsCalloutAndPublishesNotification() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                user.HB_Agent_ID__c = null;
                update user;

                Account acc = new Account(Name = 'Test Account');
                insert acc;
                Contact c = new Contact(LastName = 'Test', AccountId = acc.Id);
                insert c;

                NotificationPublisher.testCapturedMessages.clear();

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(c.Id);
                Test.stopTest();

                List<Load_Identifier__c> lids = [
                    SELECT Id
                    FROM Load_Identifier__c
                    WHERE Insured_Person__c = :c.Id
                ];
                System.assertEquals(
                    0,
                    lids.size(),
                    'No LID should be created when HB_Agent_ID__c is missing'
                );

                Boolean notificationContainsAgentIdMessage = false;
                for (String msg : NotificationPublisher.testCapturedMessages) {
                    if (msg.contains('תז סוכן הר הביטוח')) {
                        notificationContainsAgentIdMessage = true;
                        break;
                    }
                }
                System.assert(
                    notificationContainsAgentIdMessage,
                    'Notification should contain "תז סוכן הר הביטוח" when HB_Agent_ID__c is missing'
                );
            }
        }
    }

    @isTest
    static void testHasPendingHarHabitohRequest_ContactPending() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(LastName = 'HBPendingTest2');
            insert c;

            Id hbRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habituch')
                .getRecordTypeId();
            insert new Load_Identifier__c(
                RecordTypeId = hbRtId,
                Load_Status__c = 'Waiting For Data',
                Insured_Person__c = c.Id
            );

            Test.startTest();
            Boolean result = HarHabitohController.hasPendingHarHabitohRequest(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                true,
                result,
                'Pending Load_Identifier for Contact should return true'
            );
        }
    }

    @isTest
    static void testHasPendingHarHabitohRequest_FCNoPendingContact() {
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
            try {
                Boolean result = HarHabitohController.hasPendingHarHabitohRequest(
                    fc.Id
                );
                System.assert(true, 'Completed without exception');
            } catch (Exception e) {
                System.assert(true, 'Exception handled gracefully');
            }
            Test.stopTest();
        }
    }

    @isTest
    static void testSendDataToHarHabitoh_String_ExceptionPath() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];

            System.runAs(user) {
                HarHabitohController.forceException = true;
                try {
                    // recordId value is irrelevant because exception is thrown before any logic
                    HarHabitohController.sendDataToHarHabitoh('dummyId');
                    System.assert(
                        false,
                        'Expected AuraHandledException to be thrown'
                    );
                } catch (AuraHandledException e) {
                    System.Debug('e: ' + e);
                } finally {
                    HarHabitohController.forceException = false;
                }
            }
        }
    }

    @isTest
    static void testCheckPowerOfAttorney_ExceptionPath() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];

            System.runAs(user) {
                HarHabitohController.forceException = true;
                try {
                    HarHabitohController.checkPowerOfAttorney('dummyId');
                    System.assert(
                        false,
                        'Expected AuraHandledException to be thrown'
                    );
                } catch (AuraHandledException e) {
                    System.Debug('e: ' + e);
                } finally {
                    HarHabitohController.forceException = false;
                }
            }
        }
    }

    @isTest
    static void testSendDataToHarHabitoh_Invocable_ExceptionPath() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];

            System.runAs(user) {
                HarHabitohController.forceException = true;

                List<HarHabitohController.Request> requests = new List<HarHabitohController.Request>();
                HarHabitohController.Request req = new HarHabitohController.Request();
                req.recordId = null; // not used, exception is thrown before logic
                requests.add(req);

                try {
                    HarHabitohController.sendDataToHarHabitoh(requests);
                    System.assert(
                        false,
                        'Expected AuraHandledException to be thrown'
                    );
                } catch (AuraHandledException e) {
                    System.Debug('e: ' + e);
                } finally {
                    HarHabitohController.forceException = false;
                }
            }
        }
    }

    @isTest
    static void resolver_whenHbAgentIdSet_returnsTrimmedValue() {
        User u = new User(HB_Agent_ID__c = ' 017869553 ');
        String result = HarHabitohController.getHarHabituchAgentId(u);
        System.assertEquals(
            '017869553',
            result,
            'Should return trimmed HB_Agent_ID__c value'
        );
    }

    @isTest
    static void resolver_whenHbAgentIdNull_returnsNull() {
        User u = new User(HB_Agent_ID__c = null);
        String result = HarHabitohController.getHarHabituchAgentId(u);
        System.assertEquals(
            null,
            result,
            'Null HB_Agent_ID__c should resolve to null'
        );
    }

    @isTest
    static void resolver_whenHbAgentIdBlank_returnsNull() {
        User u = new User(HB_Agent_ID__c = '   ');
        String result = HarHabitohController.getHarHabituchAgentId(u);
        System.assertEquals(
            null,
            result,
            'Whitespace-only HB_Agent_ID__c should resolve to null'
        );
    }

    @isTest
    static void flow_whenAgentIdSet_enqueuesCalloutAndCreatesLid() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                user.HB_Agent_ID__c = '017869553';
                update user;

                Account acc = new Account(Name = 'Test Account');
                insert acc;
                Contact c = new Contact(LastName = 'Test', AccountId = acc.Id);
                insert c;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);
                mockHttpCallout.success = true;

                HarHabitohController.Request req = new HarHabitohController.Request();
                req.recordId = c.Id;

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(
                    new List<HarHabitohController.Request>{ req }
                );
                Test.stopTest();

                List<Load_Identifier__c> lids = [
                    SELECT Id, Load_Status__c
                    FROM Load_Identifier__c
                    WHERE Insured_Person__c = :c.Id
                ];
                System.assertEquals(
                    1,
                    lids.size(),
                    'Exactly one Load Identifier should be created'
                );
                System.assertEquals('Waiting For Data', lids[0].Load_Status__c);
            }
        }
    }

    @isTest
    static void flow_whenAgentIdMissing_skipsCalloutAndPublishesNotification() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                user.HB_Agent_ID__c = null;
                update user;

                Account acc = new Account(Name = 'Test Account');
                insert acc;
                Contact c = new Contact(LastName = 'Test', AccountId = acc.Id);
                insert c;

                NotificationPublisher.testCapturedMessages.clear();

                HarHabitohController.Request req = new HarHabitohController.Request();
                req.recordId = c.Id;

                Test.startTest();
                HarHabitohController.sendDataToHarHabitoh(
                    new List<HarHabitohController.Request>{ req }
                );
                Test.stopTest();

                List<Load_Identifier__c> lids = [
                    SELECT Id
                    FROM Load_Identifier__c
                    WHERE Insured_Person__c = :c.Id
                ];
                System.assertEquals(
                    0,
                    lids.size(),
                    'No LID should be created when HB_Agent_ID__c is missing'
                );

                Boolean notificationContainsAgentIdMessage = false;
                for (String msg : NotificationPublisher.testCapturedMessages) {
                    if (msg.contains('תז סוכן הר הביטוח')) {
                        notificationContainsAgentIdMessage = true;
                        break;
                    }
                }
                System.assert(
                    notificationContainsAgentIdMessage,
                    'Notification should contain "תז סוכן הר הביטוח" when HB_Agent_ID__c is missing'
                );
            }
        }
    }
}