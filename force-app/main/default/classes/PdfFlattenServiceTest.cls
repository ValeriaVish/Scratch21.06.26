@isTest
private class PdfFlattenServiceTest {
    // Two-stage mock: first request goes to the Lambda (returns JSON with
    // presigned URL), second request goes to S3 (returns the flattened PDF).
    private class TwoStageMock implements HttpCalloutMock {
        private final Integer lambdaStatus;
        private final Integer s3Status;
        private final String s3Body;
        private Integer callCount = 0;

        TwoStageMock(Integer lambdaStatus, Integer s3Status, String s3Body) {
            this.lambdaStatus = lambdaStatus;
            this.s3Status = s3Status;
            this.s3Body = s3Body;
        }

        public HttpResponse respond(HttpRequest req) {
            callCount++;
            HttpResponse res = new HttpResponse();
            if (callCount == 1) {
                // Lambda call
                res.setStatusCode(lambdaStatus);
                res.setBody('{"url":"https://s3.example.com/flattened.pdf"}');
            } else {
                // S3 call
                res.setStatusCode(s3Status);
                res.setBody(s3Body);
            }
            return res;
        }
    }

    @isTest
    static void flattenPdf_happyPath_returnsBlob() {
        Test.setMock(
            HttpCalloutMock.class,
            new TwoStageMock(200, 200, 'FLATTENED')
        );
        Test.startTest();
        Blob result = PdfFlattenService.flattenPdf(
            Blob.valueOf('RAW'),
            'test.pdf'
        );
        Test.stopTest();

        System.assertEquals(
            'FLATTENED',
            result.toString(),
            'Should return the S3-returned blob'
        );
    }

    @isTest
    static void flattenPdf_lambdaError_throws() {
        Test.setMock(HttpCalloutMock.class, new TwoStageMock(500, 200, ''));
        Boolean threw = false;
        Test.startTest();
        try {
            PdfFlattenService.flattenPdf(Blob.valueOf('RAW'), 'test.pdf');
        } catch (PdfFlattenService.PdfFlattenException e) {
            threw = true;
            System.assert(
                e.getMessage().contains('PDF flatten failed (500)'),
                'Exception should describe the Lambda failure: ' +
                e.getMessage()
            );
        }
        Test.stopTest();
        System.assertEquals(
            true,
            threw,
            'PdfFlattenException must propagate when Lambda errors'
        );
    }

    @isTest
    static void flattenPdf_s3Error_throws() {
        Test.setMock(HttpCalloutMock.class, new TwoStageMock(200, 403, ''));
        Boolean threw = false;
        Test.startTest();
        try {
            PdfFlattenService.flattenPdf(Blob.valueOf('RAW'), 'test.pdf');
        } catch (PdfFlattenService.PdfFlattenException e) {
            threw = true;
            System.assert(
                e.getMessage().contains('S3 download failed (403)'),
                'Exception should describe the S3 failure: ' + e.getMessage()
            );
        }
        Test.stopTest();
        System.assertEquals(
            true,
            threw,
            'PdfFlattenException must propagate when S3 errors'
        );
    }
}