@IsTest
private class EasyDocWebhookControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @IsTest
    static void testProcessJSON_Success() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create mock data
                String logId = '12345';
                String status = 'Completed';
                Boolean isForm = true;

                // Create a JSON payload
                String jsonPayload = createJsonPayload(logId, status, isForm);

                // Mock RestContext.request
                RestRequest req = new RestRequest();
                req.requestURI = '/services/apexrest/EasyDocWebhookController';
                req.httpMethod = 'POST';
                req.requestBody = Blob.valueOf(jsonPayload);
                RestContext.request = req;

                RestResponse res = new RestResponse();
                RestContext.response = res;

                // Mock PowerOfAttorneyService behavior
                Test.startTest();
                Test.setMock(
                    HttpCalloutMock.class,
                    new EnhancedMockHttpResponseGenerator()
                );
                EasyDocWebhookController.processJSON();
                Test.stopTest();
                System.Debug(RestContext.response.statusCode);
                // Verify the response
                System.assertEquals(
                    200,
                    RestContext.response.statusCode,
                    'Expected status code 200'
                );
                System.Debug(RestContext.response.responseBody);
                //System.assert(RestContext.response.responseBody.toString().contains('Log Updated successfully'), 'Expected success message in response');
            }
        }
    }

    @IsTest
    static void testProcessJSON_InvalidPayload() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create an invalid JSON payload
                String invalidJsonPayload = '{"log_id": "12345", "status": , "form": "true"}';

                // Mock RestContext.request
                RestRequest req = new RestRequest();
                req.requestURI = '/services/apexrest/EasyDocWebhookController';
                req.httpMethod = 'POST';
                req.requestBody = Blob.valueOf(invalidJsonPayload);
                RestContext.request = req;

                RestResponse res = new RestResponse();
                RestContext.response = res;

                // Mock HttpCallout behavior
                Test.startTest();
                Test.setMock(
                    HttpCalloutMock.class,
                    new EnhancedMockHttpResponseGenerator()
                );
                EasyDocWebhookController.processJSON();
                Test.stopTest();

                // Verify the response
                System.assertEquals(
                    500,
                    RestContext.response.statusCode,
                    'Expected status code 500'
                );
                System.assert(
                    RestContext.response.responseBody.toString()
                        .contains('Error'),
                    'Expected error message in response'
                );
            }
        }
    }

    @IsTest
    static void testProcessJSON_MissingFields() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create a JSON payload missing required fields
                String jsonPayload = createJsonPayload(null, 'Completed', true);

                // Mock RestContext.request
                RestRequest req = new RestRequest();
                req.requestURI = '/services/apexrest/EasyDocWebhookController';
                req.httpMethod = 'POST';
                req.requestBody = Blob.valueOf('jsonPayload');
                RestContext.request = req;

                RestResponse res = new RestResponse();
                RestContext.response = res;

                // Mock HttpCallout behavior
                Test.startTest();
                Test.setMock(
                    HttpCalloutMock.class,
                    new EnhancedMockHttpResponseGenerator()
                );
                EasyDocWebhookController.processJSON();
                Test.stopTest();

                // Verify the response
                System.assertEquals(
                    500,
                    RestContext.response.statusCode,
                    'Expected status code 500'
                );
                System.assert(
                    RestContext.response.responseBody.toString()
                        .contains('Error'),
                    'Expected error message in response'
                );
            }
        }
    }

    @IsTest
    static void testProcessJSON_NotificationPublisher() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create mock data
                String logId = '67890';
                String status = 'Pending';
                Boolean isForm = false;

                // Create a JSON payload
                String jsonPayload = createJsonPayload(logId, status, isForm);

                // Mock RestContext.request
                RestRequest req = new RestRequest();
                req.requestURI = '/services/apexrest/EasyDocWebhookController';
                req.httpMethod = 'POST';
                req.requestBody = Blob.valueOf(jsonPayload);
                RestContext.request = req;

                RestResponse res = new RestResponse();
                RestContext.response = res;

                // Mock HttpCallout behavior
                Test.startTest();
                Test.setMock(
                    HttpCalloutMock.class,
                    new EnhancedMockHttpResponseGenerator()
                );
                EasyDocWebhookController.processJSON();
                Test.stopTest();

                // Verify the response
                System.assertEquals(
                    200,
                    RestContext.response.statusCode,
                    'Expected status code 200'
                );
            }
        }
    }

    // Helper method for JSON payload creation
    private static String createJsonPayload(
        String logId,
        String status,
        Boolean isForm
    ) {
        return '{"log_id": "' +
            (logId != null ? logId : '') +
            '", "status": "' +
            status +
            '", "form": "' +
            isForm +
            '"}';
    }

    // Enhanced Mock HTTP Callout class
    private class EnhancedMockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            String endpoint = req.getEndpoint();

            // Simulate different responses based on endpoint or conditions
            if (endpoint.contains('error')) {
                res.setStatusCode(400);
                res.setBody('{"error": "Bad Request"}');
            } else if (endpoint.contains('notfound')) {
                res.setStatusCode(404);
                res.setBody('{"error": "Not Found"}');
            } else {
                res.setStatusCode(200);
                res.setBody('{"success": true}');
            }
            return res;
        }
    }
}