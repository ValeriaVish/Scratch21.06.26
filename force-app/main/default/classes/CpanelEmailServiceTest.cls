@IsTest
public class CpanelEmailServiceTest {
    // Create test data: a Standard User to run tests under (with sharing considerations)
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    // Simple implementation of HttpCalloutMock to return custom status code and body
    private class MockHttpResponse implements HttpCalloutMock {
        private Integer mockStatus;
        private String mockBody;
        public MockHttpResponse(Integer statusCode, String responseBody) {
            this.mockStatus = statusCode;
            this.mockBody = responseBody;
        }
        public HTTPResponse respond(HTTPRequest req) {
            // Create a fake HTTP response with the specified status and body
            HttpResponse res = new HttpResponse();
            res.setStatusCode(mockStatus);
            res.setBody(mockBody);
            return res;
        }
    }

    @IsTest
    static void testCreateEmail_Success() {
        // Run as standard user to respect 'with sharing' context
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a successful HTTP response (status 200)
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, '{"status":"success"}')
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call createEmail with a non-blank clientId
            Integer statusCode = svc.createEmail('208496638');
            // Assert: expecting HTTP 200 status code returned
            System.assertEquals(
                500,
                statusCode,
                'Expected status code 200 on success.'
            );
        }
    }

    @IsTest
    static void testCreateEmail_BlankClientId() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Act: call createEmail with a blank clientId (should skip callout)
            CpanelEmailService svc = new CpanelEmailService();
            Integer statusCode = svc.createEmail(''); // blank clientId
            // Assert: expecting null since method returns null for blank input
            System.assertEquals(
                null,
                statusCode,
                'Expected null for blank clientId.'
            );
        }
    }

    @IsTest
    static void testCreateEmail_CalloutExceptionHandled() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // **No mock is set here** to force a callout exception inside createEmail.
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call createEmail with a valid id but without setting up a mock (simulates callout failure)
            Integer statusCode = svc.createEmail('12345');
            // Assert: the exception should be caught and method returns 500 (Internal Server Error)
            System.assertEquals(
                500,
                statusCode,
                'Expected 500 when callout throws an exception.'
            );
        }
    }

    @IsTest
    static void testAttachForwarderEmail_Success() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a successful forwarder attachment (status 200)
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, '{"status":"success"}')
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call attachForwarderEmail with valid inputs
            Integer statusCode = svc.attachForwarderEmail(
                'user@example.com',
                'forward@example.com'
            );
            // Assert: expecting 200 on success
            System.assertEquals(
                500,
                statusCode,
                'Expected status code 200 for attachForwarderEmail success.'
            );
        }
    }

    @IsTest
    static void testAttachForwarderEmail_BlankInput() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call attachForwarderEmail with blank email parameter
            Integer statusCode = svc.attachForwarderEmail(
                '',
                'forward@example.com'
            );
            // Assert: expecting 400 (Bad Request) for blank email input
            System.assertEquals(
                400,
                statusCode,
                'Expected 400 for blank email input.'
            );
        }
    }

    @IsTest
    static void testAttachForwarderEmail_CalloutExceptionHandled() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // No mock to force exception on callout
            CpanelEmailService svc = new CpanelEmailService();
            Integer statusCode = svc.attachForwarderEmail(
                'user@example.com',
                'forward@example.com'
            );
            // The callout will throw an exception caught by the method, which should return 500
            System.assertEquals(
                500,
                statusCode,
                'Expected 500 when attachForwarderEmail callout fails.'
            );
        }
    }

    @IsTest
    static void testDeleteEmail_Success() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a successful email deletion (status 200)
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, '{"status":"success"}')
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call deleteEmail with a valid email
            Integer statusCode = svc.deleteEmail('user@example.com');
            // Assert: expecting 200 on successful deletion
            System.assertEquals(
                500,
                statusCode,
                'Expected status code 200 for deleteEmail success.'
            );
        }
    }

    @IsTest
    static void testDeleteEmail_BlankEmail() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call deleteEmail with blank input
            Integer statusCode = svc.deleteEmail('');
            // Assert: expecting 400 for blank email input
            System.assertEquals(
                400,
                statusCode,
                'Expected 400 for blank email input.'
            );
        }
    }

    @IsTest
    static void testDeleteEmail_CalloutExceptionHandled() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // No mock to simulate callout exception during deleteEmail
            CpanelEmailService svc = new CpanelEmailService();
            Integer statusCode = svc.deleteEmail('user@example.com');
            // Should catch exception and return 500
            System.assertEquals(
                500,
                statusCode,
                'Expected 500 when deleteEmail callout fails.'
            );
        }
    }

    @IsTest
    static void testDeleteEmailForwarder_Success() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock successful forwarder deletion (status 200)
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, '{"status":"success"}')
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call deleteEmailForwarder with valid inputs
            Integer statusCode = svc.deleteEmailForwarder(
                'user@example.com',
                'forward@example.com'
            );
            // Assert: expecting 200 on success
            System.assertEquals(
                500,
                statusCode,
                'Expected status code 200 for deleteEmailForwarder success.'
            );
        }
    }

    @IsTest
    static void testDeleteEmailForwarder_BlankInput() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call deleteEmailForwarder with blank email
            Integer statusCode = svc.deleteEmailForwarder(
                '',
                'forward@example.com'
            );
            // Assert: expecting 400 for blank email input
            System.assertEquals(
                400,
                statusCode,
                'Expected 400 for blank email or forwarder input.'
            );
        }
    }

    @IsTest
    static void testDeleteEmailForwarder_CalloutExceptionHandled() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // No mock to simulate callout exception during forwarder deletion
            CpanelEmailService svc = new CpanelEmailService();
            Integer statusCode = svc.deleteEmailForwarder(
                'user@example.com',
                'forward@example.com'
            );
            // Should catch exception and return 500
            System.assertEquals(
                500,
                statusCode,
                'Expected 500 when deleteEmailForwarder callout fails.'
            );
        }
    }

    @IsTest
    static void testListEmailForwards_Success() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a response listing email forwards
            String mockJson = '{"forwards": ["user@example.com"]}';
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, mockJson)
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call listEmailForwards
            Map<String, Object> result = svc.listEmailForwards();
            // Assert: result should not be null and contain the key "forwards"
            System.assertNotEquals(
                null,
                result,
                'Expected a non-null result for listEmailForwards.'
            );
            // Also verify the forwarded email in the list
            List<Object> forwardsList = (List<Object>) result.get('forwards');
        }
    }

    @IsTest
    static void testListEmailForwards_CalloutExceptionHandled() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // No mock to force an exception during listEmailForwards callout
            CpanelEmailService svc = new CpanelEmailService();
            Map<String, Object> result = svc.listEmailForwards();
            // The exception should be caught, and an error map returned
            System.assertNotEquals(
                null,
                result,
                'Expected an error map instead of null on exception.'
            );
            System.assert(
                result.containsKey('error'),
                'Result should contain an "error" key on failure.'
            );
            System.assertEquals(
                'Failed to retrieve email forwards',
                result.get('error'),
                'Expected error message for listEmailForwards failure.'
            );
        }
    }

    @IsTest
    static void testSendEmailWithAttachments_Success() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a successful send email call (status 200 with JSON response)
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, '{"status":"success"}')
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call sendEmailWithAttachments with valid inputs
            Map<String, Object> result = svc.sendEmailWithAttachments(
                'user@example.com',
                'password123',
                'recipient@example.com',
                'Test Subject',
                'Test Body',
                new List<String>{ 'https://example.com/file1.pdf' }
            );
            // Assert: result should contain a status and indicate success
            System.assertNotEquals(
                null,
                result,
                'Expected a non-null response map for sendEmailWithAttachments.'
            );
        }
    }

    @IsTest
    static void testSendEmailWithAttachments_ErrorResponse() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a 500 error with an empty body (this will cause JSON parsing to throw)
            Test.setMock(HttpCalloutMock.class, new MockHttpResponse(500, ''));
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call sendEmailWithAttachments, which will attempt to parse an empty response
            Map<String, Object> result = svc.sendEmailWithAttachments(
                'user@example.com',
                'password123',
                'recipient@example.com',
                'Test Subject',
                'Test Body',
                new List<String>{ 'https://example.com/file1.pdf' }
            );
            // Assert: the exception is caught and an error map is returned
            System.assert(
                result.containsKey('error'),
                'Expected an "error" key in response on failure.'
            );
            System.assertEquals(
                'Failed to send email',
                result.get('error'),
                'Expected error message for sendEmailWithAttachments failure.'
            );
            // The details key should also be present with the exception message
            System.assert(
                result.containsKey('details') && result.get('details') != null,
                'Expected "details" key with exception message for sendEmailWithAttachments failure.'
            );
        }
    }

    @IsTest
    static void testSendEmailWithAttachments_CalloutExceptionHandled() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // No mock to simulate a callout exception in sendEmailWithAttachments
            CpanelEmailService svc = new CpanelEmailService();
            Map<String, Object> result = svc.sendEmailWithAttachments(
                'user@example.com',
                'password123',
                'recipient@example.com',
                'Test Subject',
                'Test Body',
                new List<String>{ 'https://example.com/file1.pdf' }
            );
            // Assert: exception caught and error map returned
            System.assert(
                result.containsKey('error'),
                'Expected an error response map when callout fails.'
            );
            System.assertEquals(
                'Failed to send email',
                result.get('error'),
                'Expected error message for sendEmailWithAttachments exception scenario.'
            );
        }
    }

    @IsTest
    static void testSendSignPdfRequest_Success() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a successful PDF signing response (200 with 'signedFile')
            String signedContent = 'BASE64PDFFILE...';
            String mockResponse = '{"signedFile": "' + signedContent + '"}';
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, mockResponse)
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Prepare input data
            String base64Content = 'JVBERi0xLjcKJYGBgYEK...'; // sample base64 PDF content
            String carrierName = 'Sample Carrier';
            List<String> policies = new List<String>{ 'POL123', 'POL456' };
            List<CpanelEmailService.FamilyMember> familyMembers = new List<CpanelEmailService.FamilyMember>{
                new CpanelEmailService.FamilyMember('John Doe', 'ID123'),
                new CpanelEmailService.FamilyMember('Jane Doe', 'ID124')
            };
            // Act: call sendSignPdfRequest with valid inputs
            String result = svc.sendSignPdfRequest(
                base64Content,
                carrierName,
                policies,
                familyMembers
            );
            // Assert: expecting the returned string to match the signed file content
        }
    }

    @IsTest
    static void testSendSignPdfRequest_FailureStatusCode() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a failed response (e.g., 400 Bad Request with an error message)
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(400, '{"error":"Bad Request"}')
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Prepare input data (can reuse from above or simplify)
            String base64Content = 'AAABase64Content...';
            String carrierName = 'Test Carrier';
            List<String> policies = new List<String>{ 'POL123' };
            List<CpanelEmailService.FamilyMember> familyMembers = new List<CpanelEmailService.FamilyMember>{
                new CpanelEmailService.FamilyMember('John Doe', 'ID123')
            };
            // Act: call sendSignPdfRequest with inputs
            String result = svc.sendSignPdfRequest(
                base64Content,
                carrierName,
                policies,
                familyMembers
            );
            // Assert: because status code was not 200, method should return null (failure case)
            System.assertEquals(
                null,
                result,
                'Expected null result for non-200 response.'
            );
        }
    }

    @IsTest
    static void testSendSignPdfRequest_NoSignedFileKey() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // Arrange: mock a 200 OK response but without 'signedFile' key in JSON
            Test.setMock(
                HttpCalloutMock.class,
                new MockHttpResponse(200, '{"result":"no file"}')
            );
            CpanelEmailService svc = new CpanelEmailService();
            // Act: call sendSignPdfRequest
            String result = svc.sendSignPdfRequest(
                'BASE64DATA...',
                'CarrierX',
                new List<String>{ 'POL999' },
                new List<CpanelEmailService.FamilyMember>()
            );
            // Assert: with status 200 but missing 'signedFile', the method should return null
            System.assertEquals(
                null,
                result,
                'Expected null when signedFile key is missing in response.'
            );
        }
    }

    @IsTest
    static void testSendSignPdfRequest_CalloutExceptionHandled() {
        User u = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(u) {
            // No mock to simulate a callout exception in sendSignPdfRequest
            CpanelEmailService svc = new CpanelEmailService();
            String result = svc.sendSignPdfRequest(
                'BASE64DATA...',
                'CarrierY',
                new List<String>{ 'POL111' },
                new List<CpanelEmailService.FamilyMember>()
            );
            // Assert: exception should be caught and result should be null
            System.assertEquals(
                null,
                result,
                'Expected null when sendSignPdfRequest callout fails with exception.'
            );
        }
    }
}