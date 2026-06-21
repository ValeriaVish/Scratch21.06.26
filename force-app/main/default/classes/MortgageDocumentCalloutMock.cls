global with sharing class MortgageDocumentCalloutMock implements System.HttpCalloutMock {
    global HttpResponse respond(HttpRequest request) {
        HttpResponse res = new HttpResponse();
        res.setStatusCode(200);
        res.setBody('{"message" : "Document recieved"}');
        return res;
    }
}