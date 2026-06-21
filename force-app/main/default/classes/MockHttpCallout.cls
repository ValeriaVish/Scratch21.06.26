@isTest
public class MockHttpCallout implements HttpCalloutMock {
    public Boolean success = false;
    public Boolean fail = false;

    public HTTPResponse response = new HttpResponse();
    public String lastRequestBody; // Add this field to capture the request body

    public HTTPResponse respond(HTTPRequest req) {
        System.debug('success : ' + success);
        System.debug('fail : ' + fail);

        // Capture the request body for assertions
        lastRequestBody = req.getBody();

        HttpResponse res = new HttpResponse();
        if (req.getMethod() == 'GET' && success == true) {
            res.setStatusCode(200);
            res.setBody('{"mockResponse": "GET success"}');
            response = res;
        } else if (req.getMethod() == 'GET' && fail == true) {
            res.setStatusCode(400);
            res.setBody('{"mockResponse": "GET Failed"}');
            response = res;
        } else if (req.getMethod() == 'POST' && success == true) {
            res.setStatusCode(200);
            res.setBody('{"mockResponse": "POST success"}');
            response = res;
        } else if (req.getMethod() == 'POST' && fail == true) {
            res.setStatusCode(400);
            res.setBody('{"mockResponse": "POST Failed"}');
            response = res;
        }
        return res;
    }
}