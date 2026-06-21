@isTest
public class HttpCalloutTest {
    // Mock class for GET request
    private class MockHttpResponseGet implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"message": "Success"}');
            res.setStatusCode(200);
            return res;
        }
    }

    // Mock class for POST request
    private class MockHttpResponsePost implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status": "created"}');
            res.setStatusCode(201);
            return res;
        }
    }

    @isTest
    static void testGetHttpCallout() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGet());
        HttpResponse response = HttpCallout.getHttpCallout(
            'https://example.com'
        );
        System.assertEquals(200, response.getStatusCode());
        System.assertEquals('{"message": "Success"}', response.getBody());
    }

    @isTest
    static void testPostHttpCallout() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponsePost());
        HttpResponse response = HttpCallout.postHttpCallout(
            'https://example.com',
            '{"name": "test"}'
        );
        System.assertEquals(201, response.getStatusCode());
        System.assertEquals('{"status": "created"}', response.getBody());
    }
}