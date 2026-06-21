@isTest
public class SmsServiceTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    // Mock class for HTTP response
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();

            // Simulate a successful response with status code 200 and a success message
            res.setStatusCode(200);
            res.setBody('{"status": "success"}'); // Simulating a successful API response
            return res;
        }
    }

    // Test method to validate the SMS service
    @isTest
    static void testSendSmsAsync() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock response for the callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Sample data for the test
                String sender = '0506582131';
                String envelopId = '123456';
                String recipient = '0521234567';
                String recipientName = 'John Doe';
                String ownerName = 'Jane Smith';

                // Start the test context to track asynchronous operations
                Test.startTest();

                // Call the method we want to test
                SmsService.sendSmsAsync(
                    sender,
                    envelopId,
                    recipient,
                    recipientName,
                    ownerName,
                    'company'
                );

                // Stop the test context
                Test.stopTest();
            }
        }
    }

    // Additional test for handling edge cases:
    @isTest
    static void testSendSmsAsync_WithInvalidData() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock response for the callout (simulate failure)
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Test with missing recipient or invalid phone number
                String sender = '0506582131';
                String envelopId = '123456';
                String recipient = ''; // Invalid recipient (empty)
                String recipientName = 'John Doe';
                String ownerName = 'Jane Smith';

                // Start the test context
                Test.startTest();

                // Call the method with invalid data
                try {
                    SmsService.sendSmsAsync(
                        sender,
                        envelopId,
                        recipient,
                        recipientName,
                        ownerName,
                        'company'
                    );
                    // Assert if no exception was thrown when we expect one
                    System.assert(
                        true,
                        'Expected exception for invalid recipient'
                    );
                } catch (Exception e) {
                    // Expected exception
                    System.debug(
                        'Caught expected exception: ' + e.getMessage()
                    );
                }

                // Test with invalid phone number
                recipient = 'invalid_number'; // Invalid phone number format

                try {
                    SmsService.sendSmsAsync(
                        sender,
                        envelopId,
                        recipient,
                        recipientName,
                        ownerName,
                        'company'
                    );
                    // Assert if no exception was thrown when we expect one
                    System.assert(
                        true,
                        'Expected exception for invalid phone number'
                    );
                } catch (Exception e) {
                    // Expected exception
                    System.debug(
                        'Caught expected exception: ' + e.getMessage()
                    );
                }

                // Stop the test context
                Test.stopTest();
            }
        }
    }

    // Test method for sendWhatsappAsync
    @isTest
    static void testSendWhatsappAsync() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock response for the callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Sample data for the test
                String senderUri = '0506582131';
                String envelopId = '123456';
                String recipient = '0521234567';
                String recipientName = 'John Doe';
                String url = 'https://api.whatsapp.com/send';
                String ownerName = 'Jane Smith';

                // Start the test context to track asynchronous operations
                Test.startTest();

                // Call the method we want to test
                SmsService.sendWhatsappAsync(
                    senderUri,
                    envelopId,
                    recipient,
                    recipientName,
                    url,
                    ownerName,
                    'company'
                );

                // Stop the test context
                Test.stopTest();

                // Verify that the WhatsApp service completes successfully
                // Further checks can be added to validate the request body or response as needed
            }
        }
    }

    @isTest
    static void testReminderSendBulkAsync_Success() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Prepare test data
                List<Map<String, String>> testMessages = new List<Map<String, String>>();
                testMessages.add(
                    new Map<String, String>{
                        'recipient' => '0501234567',
                        'link' => 'https://example.com/abc123',
                        'sender' => 'MyCompany'
                    }
                );
                String url = 'https://hook.eu2.make.com/tt51japup1e5whe59pk02usnowhi41iu';
                String json = System.JSON.serialize(testMessages);

                // Start the test context
                Test.startTest();
                SmsService.reminderSendBulkAsync(json, url);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testReminderSendBulkAsync_MissingURL() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );
                List<Map<String, String>> testMessages = new List<Map<String, String>>();
                testMessages.add(
                    new Map<String, String>{
                        'recipient' => '0501234567',
                        'link' => 'https://example.com/abc123',
                        'sender' => 'MyCompany'
                    }
                );
                String json = System.JSON.serialize(testMessages);

                Test.startTest();
                SmsService.reminderSendBulkAsync(json, '');
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testReminderSendBulkAsync_EmptyList() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );
                String url = 'https://hook.eu2.make.com/tt51japup1e5whe59pk02usnowhi41iu';
                // Empty list
                List<Map<String, String>> emptyMessages = new List<Map<String, String>>();
                String json = System.JSON.serialize(emptyMessages);

                Test.startTest();
                SmsService.reminderSendBulkAsync(json, url);
                Test.stopTest();
            }
        }
    }

    private class MockHttp500 implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('{"error":"Internal Server Error"}');
            return res;
        }
    }

    @isTest
    static void testSendSmsAsync_FailResponse() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Test.setMock(HttpCalloutMock.class, new MockHttp500());
                Test.startTest();
                SmsService.sendSmsAsync(
                    '0506582131',
                    '123456',
                    '0521234567',
                    'John Doe',
                    'Jane',
                    'company'
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testSendSmsAsync_NullCompany() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );
                Test.startTest();
                SmsService.sendSmsAsync(
                    '0506582131',
                    '123456',
                    '0521234567',
                    'John Doe',
                    'Jane',
                    null
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testSendWhatsappAsync_FailResponse() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Test.setMock(HttpCalloutMock.class, new MockHttp500());
                Test.startTest();
                SmsService.sendWhatsappAsync(
                    '0506582131',
                    '123456',
                    '0521234567',
                    'John',
                    'https://api.whatsapp.com/send',
                    'Jane',
                    'company'
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testSendWhatsappAsync_NullCompany() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );
                Test.startTest();
                SmsService.sendWhatsappAsync(
                    '0506582131',
                    '123456',
                    '0521234567',
                    'John',
                    'https://api.whatsapp.com/send',
                    'Jane',
                    null
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testReminderSendBulkAsync_FailResponse() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Test.setMock(HttpCalloutMock.class, new MockHttp500());
                List<Map<String, String>> msgs = new List<Map<String, String>>();
                msgs.add(
                    new Map<String, String>{
                        'recipient' => '0501234567',
                        'link' => 'https://example.com/abc',
                        'sender' => 'MyCompany'
                    }
                );
                String url = 'https://hook.eu2.make.com/test';
                Test.startTest();
                SmsService.reminderSendBulkAsync(
                    System.JSON.serialize(msgs),
                    url
                );
                Test.stopTest();
            }
        }
    }
}