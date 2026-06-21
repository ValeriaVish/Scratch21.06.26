@IsTest
public class ReminderSenderQueueableTest {
    // Mock class for HTTP callouts made by SmsService
    public class SmsServiceMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status":"success"}');
            res.setStatusCode(200);
            return res;
        }
    }

    @IsTest
    static void testExecute_AllValid() {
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
                List<String> recipients = new List<String>{ '12345', '67890' };
                List<String> links = new List<String>{
                    'http://link1.com',
                    'http://link2.com'
                };
                List<String> whatsappUrls = new List<String>{
                    'http://wa1.com',
                    'http://wa2.com'
                };
                List<String> senders = new List<String>{ 'Sender1', 'Sender2' };
                List<Boolean> sendViaEmail = new List<Boolean>{ false, false };
                List<Boolean> sendViaWhatsapp = new List<Boolean>{
                    false,
                    true
                };
                List<Boolean> sendViaSMS = new List<Boolean>{ true, false };
                String url = 'Sender2';
                Test.setMock(HttpCalloutMock.class, new SmsServiceMock());

                Test.startTest();
                ReminderSenderQueueable queueable = new ReminderSenderQueueable(
                    recipients,
                    links,
                    whatsappUrls,
                    senders,
                    sendViaEmail,
                    sendViaWhatsapp,
                    sendViaSMS,
                    url
                );
                System.enqueueJob(queueable);
                Test.stopTest();
            }
        }
    }

    @IsTest
    static void testExecute_BlankSenderAndWhatsappUrl() {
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
                List<String> recipients = new List<String>{ '12345' };
                List<String> links = new List<String>{ 'http://link.com' };
                List<String> whatsappUrls = new List<String>{ '' }; // blank whatsappUrl
                List<String> senders = new List<String>{ '' }; // blank sender
                List<Boolean> sendViaEmail = new List<Boolean>{};
                List<Boolean> sendViaWhatsapp = new List<Boolean>{};
                List<Boolean> sendViaSMS = new List<Boolean>{};
                String url = 'Sender2';

                Test.setMock(HttpCalloutMock.class, new SmsServiceMock());

                Test.startTest();
                ReminderSenderQueueable queueable = new ReminderSenderQueueable(
                    recipients,
                    links,
                    whatsappUrls,
                    senders,
                    sendViaEmail,
                    sendViaWhatsapp,
                    sendViaSMS,
                    url
                );
                System.enqueueJob(queueable);
                Test.stopTest();
            }
        }
    }

    @IsTest
    static void testExecute_BlankRecipientAndLink() {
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
                List<String> recipients = new List<String>{ '' };
                List<String> links = new List<String>{ '' };
                List<String> whatsappUrls = new List<String>{ 'http://wa.com' };
                List<String> senders = new List<String>{ 'Sender' };
                List<Boolean> sendViaEmail = new List<Boolean>{};
                List<Boolean> sendViaWhatsapp = new List<Boolean>{};
                List<Boolean> sendViaSMS = new List<Boolean>{};
                String url = 'Sender2';

                Test.setMock(HttpCalloutMock.class, new SmsServiceMock());

                Test.startTest();
                ReminderSenderQueueable queueable = new ReminderSenderQueueable(
                    recipients,
                    links,
                    whatsappUrls,
                    senders,
                    sendViaEmail,
                    sendViaWhatsapp,
                    sendViaSMS,
                    url
                );
                System.enqueueJob(queueable);
                Test.stopTest();
            }
        }
    }

    @IsTest
    static void testExecute_ListsOfDifferentSizes() {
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
                // links list is shorter, so only one iteration in loop
                List<String> recipients = new List<String>{
                    'recipient1',
                    'recipient2'
                };
                List<String> links = new List<String>{ 'http://link.com' };
                List<String> whatsappUrls = new List<String>{
                    'http://wa1.com',
                    'http://wa2.com'
                };
                List<String> senders = new List<String>{ 'sender1', 'sender2' };
                List<Boolean> sendViaEmail = new List<Boolean>{ false, false };
                List<Boolean> sendViaWhatsapp = new List<Boolean>{
                    false,
                    true
                };
                List<Boolean> sendViaSMS = new List<Boolean>{ true, false };
                String url = 'Sender2';

                Test.setMock(HttpCalloutMock.class, new SmsServiceMock());

                Test.startTest();
                ReminderSenderQueueable queueable = new ReminderSenderQueueable(
                    recipients,
                    links,
                    whatsappUrls,
                    senders,
                    sendViaEmail,
                    sendViaWhatsapp,
                    sendViaSMS,
                    url
                );
                System.enqueueJob(queueable);
                Test.stopTest();
            }
        }
    }
}