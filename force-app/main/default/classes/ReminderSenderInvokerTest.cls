@IsTest
public class ReminderSenderInvokerTest {
    // Mock for HTTP callouts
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
    static void testSend_WithValidRequest() {
        // Prepare the input request
        ReminderSenderInvoker.Request input = new ReminderSenderInvoker.Request();
        input.recipients = new List<String>{ '1234567890' };
        input.links = new List<String>{ 'http://example.com' };
        input.whatsappUrls = new List<String>{ 'http://wa.me/1234567890' };
        input.senders = new List<String>{ 'SENDER_ID' };
        input.sendViaEmail = new List<Boolean>{ false };
        input.sendViaWhatsapp = new List<Boolean>{ true };
        input.sendViaSMS = new List<Boolean>{ true };
        input.url = 'http://wa.me/test/1234567890';
        // Add it to the input list
        List<ReminderSenderInvoker.Request> inputList = new List<ReminderSenderInvoker.Request>{
            input
        };

        // Set the callout mock
        Test.setMock(HttpCalloutMock.class, new SmsServiceMock());

        // Run test with enqueued job
        Test.startTest();
        ReminderSenderInvoker.send(inputList);
        Test.stopTest();

        // Optionally verify outcomes (e.g., check debug logs or enqueue success if needed)
    }

    @IsTest
    static void testSend_WithEmptyList() {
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
                Test.startTest();
                ReminderSenderInvoker.send(
                    new List<ReminderSenderInvoker.Request>()
                );
                Test.stopTest();
            }
        }
    }

    @IsTest
    static void testSend_WithNull() {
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
                Test.startTest();
                ReminderSenderInvoker.send(null);
                Test.stopTest();
            }
        }
    }
}