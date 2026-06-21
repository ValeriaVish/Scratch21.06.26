@IsTest
private class LackOfClaimsPollerQueueableTest {

    @TestSetup
    static void setup() {
        Get_Car_Insurance_Settings__c s = new Get_Car_Insurance_Settings__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            API_Key__c = 'test-key',
            Basic_Auth_Header__c = 'dGVzdDp0ZXN0',
            Inbound_Callback_Secret__c = 'test-secret'
        );
        insert s;
        insert new ProFin__Offer__c(Name = 'Test Offer');
    }

    // ── PDF ready on first poll ──────────────────────────────────────────
    @IsTest
    static void testPollReady() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        String pdfB64 = EncodingUtil.base64Encode(Blob.valueOf('%PDF-poller-test'));

        Test.setMock(HttpCalloutMock.class, new MockPoll(200,
            '{"status":"ready","pdfBase64":"' + pdfB64 + '","fileName":"test.pdf"}'));

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 0));
        Test.stopTest();

        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(1, links.size(), 'PDF should be linked to the Offer');
    }

    // ── Pending response → re-enqueues (attempt increments) ─────────────
    @IsTest
    static void testPollPending() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new MockPoll(202, '{"status":"pending"}'));

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 0));
        Test.stopTest();

        // No PDF attached — still pending
        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(0, links.size(), 'No PDF should be attached while pending');
    }

    // ── Max attempts reached → stops, no exception ───────────────────────
    @IsTest
    static void testPollMaxAttempts() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new MockPoll(202, '{"status":"pending"}'));

        Test.startTest();
        // Attempt = MAX_ATTEMPTS (10) → should return immediately without callout
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 10));
        Test.stopTest();

        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(0, links.size());
    }

    // ── HTTP error → re-enqueues gracefully ─────────────────────────────
    @IsTest
    static void testPollHttpError() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new MockPoll(500, '{"error":"server error"}'));

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 0));
        Test.stopTest();

        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(0, links.size());
    }

    // ── Ready response with binary PDF ───────────────────────────────────
    @IsTest
    static void testPollBinaryPdf() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new BinaryMockPoll());

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 0));
        Test.stopTest();

        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(1, links.size(), 'Binary PDF should be linked to the Offer');
    }

    // ── Null carNumber falls back to offerId in filename ─────────────────
    @IsTest
    static void testPollNullCarNumber() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        String pdfB64 = EncodingUtil.base64Encode(Blob.valueOf('%PDF-null-car'));

        Test.setMock(HttpCalloutMock.class, new MockPoll(200,
            '{"status":"ready","pdfBase64":"' + pdfB64 + '"}'));

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, null, 0));
        Test.stopTest();

        List<ContentDocumentLink> links = [SELECT ContentDocument.Title FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(1, links.size());
        System.assert(links[0].ContentDocument.Title.contains(String.valueOf(o.Id)),
            'Filename should contain offerId when carNumber is null');
    }

    // ── Callout exception → requeue ───────────────────────────────────────
    @IsTest
    static void testPollCalloutException() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new ExceptionMockPoll());

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 0));
        Test.stopTest();

        // No PDF attached — exception was caught and job was re-enqueued
        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(0, links.size());
    }

    // ── status=processing body is treated as pending ─────────────────────
    @IsTest
    static void testPollProcessingStatus() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        Test.setMock(HttpCalloutMock.class, new MockPoll(200, '{"status":"processing"}'));

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 0));
        Test.stopTest();

        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(0, links.size(), 'status=processing should re-enqueue, not attach');
    }

    // ── 5xx with status=processing body is treated as error, not pending ──
    @IsTest
    static void testPoll500WithProcessingBodyIsError() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];

        // 500 status — isPending must NOT return true even if body has status=processing
        Test.setMock(HttpCalloutMock.class, new MockPoll(500, '{"status":"processing"}'));

        Test.startTest();
        System.enqueueJob(new LackOfClaimsPollerQueueable(o.Id, '12-345-67', 0));
        Test.stopTest();

        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :o.Id];
        System.assertEquals(0, links.size());
    }

    // ── Mocks ────────────────────────────────────────────────────────────

    private class MockPoll implements HttpCalloutMock {
        Integer code;
        String body;
        MockPoll(Integer c, String b) { code = c; body = b; }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setBody(body);
            return res;
        }
    }

    private class BinaryMockPoll implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/pdf');
            res.setBodyAsBlob(Blob.valueOf('%PDF-binary-content'));
            return res;
        }
    }

    private class ExceptionMockPoll implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            CalloutException e = (CalloutException) CalloutException.class.newInstance();
            e.setMessage('Read timed out');
            throw e;
        }
    }
}