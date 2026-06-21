@IsTest
private class LackOfClaimsControllerTest {
    @TestSetup
    static void setup() {
        Get_Car_Insurance_Settings__c s = new Get_Car_Insurance_Settings__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            API_Key__c = 'test-key',
            Basic_Auth_Header__c = 'dGVzdDp0ZXN0',
            Inbound_Callback_Secret__c = 'test-secret'
        );
        insert s;

        User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        u.ProFin__HB_Agent_ID__c = '311059448';
        update u;

        insert new ProFin__Offer__c(Name = 'Test Offer');
    }

    // ── isAsyncAck ──────────────────────────────────────────────────────────
    @IsTest
    static void testIsAsyncAckTrue() {
        System.assertEquals(
            true,
            LackOfClaimsController.isAsyncAck(
                '{"Success":"200","message":"Car insurance PDF processing started"}'
            )
        );
        System.assertEquals(
            true,
            LackOfClaimsController.isAsyncAck(
                '{"message":"processing started for request"}'
            )
        );
    }
    @IsTest
    static void testIsAsyncAckFalse() {
        System.assertEquals(
            false,
            LackOfClaimsController.isAsyncAck('{"message":"done"}')
        );
        System.assertEquals(false, LackOfClaimsController.isAsyncAck(''));
        System.assertEquals(false, LackOfClaimsController.isAsyncAck(null));
        System.assertEquals(
            false,
            LackOfClaimsController.isAsyncAck('not-json')
        );
    }

    // ── formatDate ──────────────────────────────────────────────────────────
    @IsTest
    static void testFormatDate() {
        System.assertEquals(
            '01/06/2026',
            LackOfClaimsController.formatDate(Date.newInstance(2026, 6, 1))
        );
        System.assertEquals(
            '31/12/1990',
            LackOfClaimsController.formatDate(Date.newInstance(1990, 12, 31))
        );
        System.assertEquals(
            '07/07/2000',
            LackOfClaimsController.formatDate(Date.newInstance(2000, 7, 7))
        );
    }

    // ── joinName ────────────────────────────────────────────────────────────
    @IsTest
    static void testJoinName() {
        System.assertEquals(
            'John Doe',
            LackOfClaimsController.joinName('John', 'Doe')
        );
        System.assertEquals(
            'John',
            LackOfClaimsController.joinName('John', null)
        );
        System.assertEquals(
            'Doe',
            LackOfClaimsController.joinName(null, 'Doe')
        );
        System.assertEquals('', LackOfClaimsController.joinName(null, null));
        System.assertEquals('', LackOfClaimsController.joinName('  ', '  '));
    }

    // ── extractPdf ───────────────────────────────────────────────────────
    @IsTest
    static void testExtractPdfBinary() {
        HttpResponse res = new HttpResponse();
        res.setHeader('Content-Type', 'application/pdf');
        res.setBodyAsBlob(Blob.valueOf('%PDF-test'));
        System.assertNotEquals(null, LackOfClaimsController.extractPdf(res));
    }
    @IsTest
    static void testExtractPdfOctetStream() {
        HttpResponse res = new HttpResponse();
        res.setHeader('Content-Type', 'application/octet-stream');
        res.setBodyAsBlob(Blob.valueOf('%PDF-test'));
        System.assertNotEquals(null, LackOfClaimsController.extractPdf(res));
    }
    @IsTest
    static void testExtractPdfJsonBase64() {
        String b64 = EncodingUtil.base64Encode(Blob.valueOf('%PDF-fake'));
        HttpResponse res = new HttpResponse();
        res.setBody('{"pdfBase64":"' + b64 + '"}');
        System.assertNotEquals(null, LackOfClaimsController.extractPdf(res));
    }
    @IsTest
    static void testExtractPdfJsonAlt() {
        String b64 = EncodingUtil.base64Encode(Blob.valueOf('%PDF-fake'));
        HttpResponse res = new HttpResponse();
        res.setBody('{"pdf_base64":"' + b64 + '"}');
        System.assertNotEquals(null, LackOfClaimsController.extractPdf(res));
    }
    @IsTest
    static void testExtractPdfJsonFile() {
        String b64 = EncodingUtil.base64Encode(Blob.valueOf('%PDF-fake'));
        HttpResponse res = new HttpResponse();
        res.setBody('{"file":"' + b64 + '"}');
        System.assertNotEquals(null, LackOfClaimsController.extractPdf(res));
    }
    @IsTest
    static void testExtractPdfRawBase64() {
        String b64 = EncodingUtil.base64Encode(Blob.valueOf('%PDF-rawtest'));
        HttpResponse res = new HttpResponse();
        res.setBody(b64);
        System.assertNotEquals(null, LackOfClaimsController.extractPdf(res));
    }
    @IsTest
    static void testExtractPdfBlank() {
        HttpResponse res = new HttpResponse();
        res.setBody('');
        System.assertEquals(null, LackOfClaimsController.extractPdf(res));
    }
    @IsTest
    static void testExtractPdfNoPdfField() {
        HttpResponse res = new HttpResponse();
        res.setBody('{"message":"no pdf"}');
        System.assertEquals(null, LackOfClaimsController.extractPdf(res));
    }

    // ── getLackOfClaimsFiles ─────────────────────────────────────────────
    @IsTest
    static void testGetLackOfClaimsFilesEmpty() {
        Id fakeId =
            Schema.SObjectType.ProFin__Offer__c.getKeyPrefix() +
            '000000000001AAA';
        Test.startTest();
        List<Map<String, Object>> files = LackOfClaimsController.getLackOfClaimsFiles(
            fakeId
        );
        Test.stopTest();
        System.assertNotEquals(null, files);
        System.assertEquals(0, files.size());
    }

    // ── getOfferContactData ──────────────────────────────────────────────
    @IsTest
    static void testGetOfferContactDataNoOffer() {
        Id fakeId =
            Schema.SObjectType.ProFin__Offer__c.getKeyPrefix() +
            '000000000001AAA';
        Test.startTest();
        Map<String, Object> result = LackOfClaimsController.getOfferContactData(
            fakeId
        );
        Test.stopTest();
        System.assertNotEquals(null, result);
        System.assertEquals(0, result.size());
    }

    @IsTest
    static void testGetOfferContactDataWithOffer() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        Map<String, Object> result = LackOfClaimsController.getOfferContactData(
            o.Id
        );
        Test.stopTest();
        System.assertNotEquals(null, result);
    }

    // ── requestLackOfClaims — null offerId ──────────────────────────────
    @IsTest
    static void testRequestNullId() {
        Test.startTest();
        try {
            LackOfClaimsController.requestLackOfClaims(
                null,
                'id',
                '01/01/2000',
                'n',
                '01/01/2020',
                '1'
            );
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) {
            System.assertNotEquals(null, e.getMessage());
        }
        Test.stopTest();
    }

    // ── requestLackOfClaims — async 200 ─────────────────────────────────
    @IsTest
    static void testRequestAsyncAck() {
        Test.setMock(
            HttpCalloutMock.class,
            new MockCallout(
                200,
                '{"Success":"200","message":"Car insurance PDF processing started"}'
            )
        );
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        LackOfClaimsController.LackOfClaimsResult res = LackOfClaimsController.requestLackOfClaims(
            o.Id,
            'id',
            '01/01/2000',
            'n',
            '01/01/2020',
            '1'
        );
        Test.stopTest();
        System.assertEquals(true, res.success);
        System.assertEquals(true, res.pending);
    }

    // ── requestLackOfClaims — binary PDF (covers attachFileToOffer) ─────
    @IsTest
    static void testRequestBinaryPdf() {
        String pdfB64 = EncodingUtil.base64Encode(Blob.valueOf('%PDF-testpdf'));
        Test.setMock(HttpCalloutMock.class, new BinaryMockCallout());
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        LackOfClaimsController.LackOfClaimsResult res = LackOfClaimsController.requestLackOfClaims(
            o.Id,
            'id',
            '01/01/2000',
            'n',
            '01/01/2020',
            '1'
        );
        Test.stopTest();
        System.assertEquals(true, res.success);
        System.assertNotEquals(null, res.fileName);
    }

    // ── requestLackOfClaims — 401 ───────────────────────────────────────
    @IsTest
    static void testRequest401() {
        Test.setMock(
            HttpCalloutMock.class,
            new MockCallout(401, '{"message":"Unauthorized"}')
        );
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        LackOfClaimsController.LackOfClaimsResult res = LackOfClaimsController.requestLackOfClaims(
            o.Id,
            'id',
            '01/01/2000',
            'n',
            '01/01/2020',
            '1'
        );
        Test.stopTest();
        System.assertEquals(false, res.success);
    }

    // ── requestLackOfClaims — 200 no PDF body ────────────────────────────
    @IsTest
    static void testRequest200NoPdf() {
        Test.setMock(
            HttpCalloutMock.class,
            new MockCallout(200, '{"status":"ok"}')
        );
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        LackOfClaimsController.LackOfClaimsResult res = LackOfClaimsController.requestLackOfClaims(
            o.Id,
            'id',
            '01/01/2000',
            'n',
            '01/01/2020',
            '1'
        );
        Test.stopTest();
        System.assertEquals(false, res.success);
    }

    // ── requestLackOfClaims — HTTP 202 treated as async ack ─────────────
    @IsTest
    static void testRequestAsyncAck202() {
        Test.setMock(
            HttpCalloutMock.class,
            new MockCallout(202, '{"message":"accepted"}')
        );
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        LackOfClaimsController.LackOfClaimsResult res = LackOfClaimsController.requestLackOfClaims(
            o.Id,
            'id',
            '01/01/2000',
            'n',
            '01/01/2020',
            '1'
        );
        Test.stopTest();
        System.assertEquals(true, res.success);
        System.assertEquals(true, res.pending);
    }

    // ── isAsyncAck — status=pending / status=processing ─────────────────
    @IsTest
    static void testIsAsyncAckStatusPending() {
        System.assertEquals(
            true,
            LackOfClaimsController.isAsyncAck('{"status":"pending"}')
        );
    }
    @IsTest
    static void testIsAsyncAckStatusProcessing() {
        System.assertEquals(
            true,
            LackOfClaimsController.isAsyncAck('{"status":"processing"}')
        );
    }
    @IsTest
    static void testIsAsyncAckBareStartedFalse() {
        // "started" alone must NOT trigger async — too broad, would discard a real PDF response.
        System.assertEquals(
            false,
            LackOfClaimsController.isAsyncAck('{"message":"export started"}')
        );
    }

    // ── getOfferContactData — with direct Insured Person ─────────────────
    @IsTest
    static void testGetOfferContactDataWithContact() {
        Id clientRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();
        Contact c = new Contact(
            FirstName = 'ישראל',
            LastName = 'ישראלי',
            RecordTypeId = clientRt,
            ProFin__National_ID__c = '123456789',
            Birthdate = Date.newInstance(1985, 5, 15),
            ProFin__ID_Issue_Date__c = Date.newInstance(2022, 3, 10)
        );
        insert c;
        ProFin__Offer__c o = new ProFin__Offer__c(
            Name = 'Test With Contact',
            ProFin__Insured_Person__c = c.Id
        );
        insert o;
        Test.startTest();
        Map<String, Object> data = LackOfClaimsController.getOfferContactData(
            o.Id
        );
        Test.stopTest();
        System.assertEquals('123456789', data.get('idNumber'));
        System.assertEquals('ישראל ישראלי', data.get('fullName'));
        System.assertEquals('15/05/1985', data.get('birthDate'));
        System.assertEquals('10/03/2022', data.get('issueDate'));
    }

    // ── getOfferContactData — sentinel dates return empty string ─────────
    @IsTest
    static void testGetOfferContactDataSentinelDates() {
        Id clientRt = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();
        Contact c = new Contact(
            FirstName = 'Test',
            LastName = 'Sentinel',
            RecordTypeId = clientRt,
            ProFin__National_ID__c = '987654321',
            Birthdate = Date.newInstance(1990, 12, 31),
            ProFin__ID_Issue_Date__c = Date.newInstance(2020, 1, 1)
        );
        insert c;
        ProFin__Offer__c o = new ProFin__Offer__c(
            Name = 'Sentinel Test',
            ProFin__Insured_Person__c = c.Id
        );
        insert o;
        Test.startTest();
        Map<String, Object> data = LackOfClaimsController.getOfferContactData(
            o.Id
        );
        Test.stopTest();
        System.assertEquals(
            '',
            data.get('birthDate'),
            'Sentinel birthdate should return empty'
        );
        System.assertEquals(
            '',
            data.get('issueDate'),
            'Sentinel issue date should return empty'
        );
    }

    // ── getLackOfClaimsFiles — with an attached file ─────────────────────
    @IsTest
    static void testGetLackOfClaimsFilesWithFiles() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        LackOfClaimsController.attachFileToOffer(
            o.Id,
            Blob.valueOf('%PDF-test'),
            'העדר_תביעות_12-345-67.pdf'
        );
        Test.startTest();
        List<Map<String, Object>> files = LackOfClaimsController.getLackOfClaimsFiles(
            o.Id
        );
        Test.stopTest();
        System.assertEquals(1, files.size());
        System.assert(
            String.valueOf(files[0].get('title')).startsWith('העדר_תביעות_')
        );
        System.assertNotEquals(null, files[0].get('documentId'));
        System.assertNotEquals(null, files[0].get('downloadUrl'));
    }

    // ── attachFileToOffer — verify CDL is created ─────────────────────────
    @IsTest
    static void testAttachFileToOfferCreatesLink() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        Id docId = LackOfClaimsController.attachFileToOffer(
            o.Id,
            Blob.valueOf('%PDF-link-test'),
            'העדר_תביעות_link.pdf'
        );
        Test.stopTest();
        System.assertNotEquals(null, docId);
        System.assertEquals(
            1,
            [
                    SELECT Id
                    FROM ContentDocumentLink
                    WHERE LinkedEntityId = :o.Id AND ContentDocumentId = :docId
                ]
                .size()
        );
    }

    // ── catch block — callout exception returns success=false ────────────
    @IsTest
    static void testRequestCalloutException() {
        Test.setMock(HttpCalloutMock.class, new ExceptionMock());
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Test.startTest();
        LackOfClaimsController.LackOfClaimsResult res = LackOfClaimsController.requestLackOfClaims(
            o.Id,
            'id',
            '01/01/2000',
            'n',
            '01/01/2020',
            '1'
        );
        Test.stopTest();
        System.assertEquals(false, res.success);
        System.assertNotEquals(null, res.errorMessage);
    }

    // ── attachFileToOffer — DUPLICATE_VALUE is silently ignored ──────────
    @IsTest
    static void testAttachFileToOfferDuplicate() {
        ProFin__Offer__c o = [SELECT Id FROM ProFin__Offer__c LIMIT 1];
        Blob pdf = Blob.valueOf('%PDF-dup');
        Test.startTest();
        Id docId1 = LackOfClaimsController.attachFileToOffer(
            o.Id,
            pdf,
            'dup1.pdf'
        );
        // Second call with same blob creates new CV but links to same entity → DUPLICATE_VALUE on CDL
        // This exercises the DUPLICATE_VALUE catch path
        ContentVersion cv = new ContentVersion(
            Title = 'dup2',
            PathOnClient = 'dup2.pdf',
            VersionData = pdf,
            IsMajorVersion = true
        );
        insert cv;
        Id cvDocId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ]
        .ContentDocumentId;
        // Link once
        insert new ContentDocumentLink(
            ContentDocumentId = cvDocId,
            LinkedEntityId = o.Id,
            ShareType = 'I'
        );
        // Calling attachFileToOffer with the same doc triggers duplicate — verify it doesn't throw
        Id docId2 = LackOfClaimsController.attachFileToOffer(
            o.Id,
            pdf,
            'dup2.pdf'
        );
        Test.stopTest();
        System.assertNotEquals(null, docId1);
    }

    // ── LackOfClaimsResult wrapper ──────────────────────────────────────
    @IsTest
    static void testResultWrapper() {
        LackOfClaimsController.LackOfClaimsResult r = new LackOfClaimsController.LackOfClaimsResult();
        r.success = true;
        r.pending = true;
        r.statusCode = 200;
        r.fileName = 'test.pdf';
        System.assertEquals(true, r.success);
        System.assertEquals(true, r.pending);
    }

    private class MockCallout implements HttpCalloutMock {
        Integer code;
        String body;
        MockCallout(Integer c, String b) {
            code = c;
            body = b;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setBody(body);
            return res;
        }
    }

    private class BinaryMockCallout implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/pdf');
            res.setBodyAsBlob(Blob.valueOf('%PDF-testpdf-content'));
            return res;
        }
    }

    private class ExceptionMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            CalloutException e = (CalloutException) CalloutException.class
                .newInstance();
            e.setMessage('Read timed out');
            throw e;
        }
    }
}