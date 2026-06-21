@isTest
public class SendEmailQueueableTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testSendEmailQueueable() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // ✅ Test Data Setup
                String clientEmail = 'test@example.com';
                String clientPassword = 'securepassword';

                // Multiple carrier emails
                List<String> carrierEmails = new List<String>{
                    'carrier1@example.com',
                    'carrier2@example.com'
                };

                List<String> subjects = new List<String>{
                    'Subject for Carrier 1',
                    'Subject for Carrier 2'
                };

                List<String> bodies = new List<String>{
                    'Body for Carrier 1',
                    'Body for Carrier 2'
                };

                // ✅ Attachments mapped correctly per carrier
                Map<String, List<String>> attachments = new Map<String, List<String>>();

                attachments.put(
                    'carrier1@example.com',
                    new List<String>{
                        'https://example.com/carrier1_poa.pdf',
                        'https://example.com/carrier1_license.pdf'
                    }
                );

                attachments.put(
                    'carrier2@example.com',
                    new List<String>{
                        'https://example.com/carrier2_poa.pdf',
                        'https://example.com/carrier2_license.pdf'
                    }
                );

                // ✅ Mock CpanelEmailService
                TestCpanelEmailService mockService = new TestCpanelEmailService();
                Test.setMock(HttpCalloutMock.class, mockService);

                // ✅ Create instance of Queueable class with bulk data
                SendEmailQueueable job = new SendEmailQueueable(
                    clientEmail,
                    clientPassword,
                    carrierEmails,
                    subjects,
                    bodies,
                    attachments
                );

                // ✅ Enqueue the job
                Test.startTest();
                System.enqueueJob(job);
                Test.stopTest();

                // ✅ Validate that the mocked service was called for each carrier
                System.assertEquals(
                    2,
                    mockService.callCount,
                    'Expected email service to be called for each carrier'
                );
            }
        }
    }

    /**
     * ✅ Mock implementation of CpanelEmailService to simulate email sending response.
     */
    private class TestCpanelEmailService implements HttpCalloutMock {
        public Integer callCount = 0;

        public HTTPResponse respond(HTTPRequest req) {
            callCount++;

            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(
                '{"status": "success", "message": "Email sent successfully"}'
            );
            return res;
        }
    }
}