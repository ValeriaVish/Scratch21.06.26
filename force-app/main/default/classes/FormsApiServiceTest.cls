/**
 * @description Test class for FormsApiService with mock HTTP responses
 */
@isTest
private class FormsApiServiceTest {
    /**
     * @description Mock HTTP callout for 2Team Forms API
     */
    private class MockHttpResponse implements HttpCalloutMock {
        private String endpoint;

        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/forms/jobs')) {
                // Poll response - return done status
                res.setStatusCode(200);
                res.setBody(
                    '{"status":"done","result":"https://forms.2team.co.il/form/abc123"}'
                );
            } else {
                // Submit response - return job_id
                res.setStatusCode(202);
                res.setBody('{"job_id":"job-123","status":"pending"}');
            }
            return res;
        }
    }

    @isTest
    static void testSubmitFormJob_Success() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponse());

        Map<String, Object> payload = new Map<String, Object>{
            'test' => 'data'
        };

        Test.startTest();
        FormsApiService service = new FormsApiService();
        FormsApiService.FormJobResult result = service.submitFormJob(
            payload,
            'user-123'
        );
        Test.stopTest();

        System.assertEquals(true, result.success, 'Submit should succeed');
        System.assertEquals('job-123', result.jobId, 'Should return job ID');
        System.assertEquals(
            'pending',
            result.status,
            'Status should be pending'
        );
    }

    @isTest
    static void testPollFormJob_Success() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponse());

        Test.startTest();
        FormsApiService service = new FormsApiService();
        FormsApiService.FormPollResult result = service.pollFormJob('job-123');
        Test.stopTest();

        System.assertEquals(true, result.done, 'Job should be done');
        System.assertEquals('done', result.status, 'Status should be done');
        System.assertEquals(
            'https://forms.2team.co.il/form/abc123',
            result.formUrl,
            'Should return form URL'
        );
        System.assertEquals(false, result.isError, 'Should not be an error');
    }
}