@isTest
private class PdfFlattenQueueableTest {
    private class HappyMock implements HttpCalloutMock {
        private Integer callCount = 0;
        public HttpResponse respond(HttpRequest req) {
            callCount++;
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            if (callCount == 1) {
                res.setBody('{"url":"https://s3.example.com/flattened.pdf"}');
            } else {
                res.setBody('FLATTENED');
            }
            return res;
        }
    }

    private class FailingLambdaMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(503);
            res.setBody('Service Unavailable');
            return res;
        }
    }

    private static Id createPfParent() {
        Load_Identifier__c parent = new Load_Identifier__c();
        insert parent;
        return parent.Id;
    }

    private static ContentVersion uploadPdf(
        Id firstPublishLocationId,
        Integer sizeBytes
    ) {
        ContentVersion cv = new ContentVersion();
        cv.Title = 'sample';
        cv.PathOnClient = 'sample.pdf';
        cv.VersionData = Blob.valueOf('x'.repeat(sizeBytes));
        cv.FirstPublishLocationId = firstPublishLocationId;
        insert cv;
        return cv;
    }

    @isTest
    static void scoping_skipsCvWithNoAllowedParent() {
        ContentVersion cv = uploadPdf(null, 100);

        Test.setMock(HttpCalloutMock.class, new HappyMock());
        Test.startTest();
        System.enqueueJob(new PdfFlattenQueueable(new List<Id>{ cv.Id }));
        Test.stopTest();

        Integer flattenedCount = [
            SELECT COUNT()
            FROM ContentVersion
            WHERE
                ContentDocumentId = :[
                    SELECT ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :cv.Id
                ]
                .ContentDocumentId
                AND ReasonForChange = 'FLATTENED_PDF'
        ];
        System.assertEquals(
            0,
            flattenedCount,
            'Non-allowed-parent CVs must be skipped'
        );
    }

    @isTest
    static void happyPath_insertsFlattenedVersion() {
        Id parentId = createPfParent();
        ContentVersion cv = uploadPdf(parentId, 500);

        Test.setMock(HttpCalloutMock.class, new HappyMock());
        Test.startTest();
        System.enqueueJob(new PdfFlattenQueueable(new List<Id>{ cv.Id }));
        Test.stopTest();

        Id docId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ]
        .ContentDocumentId;
        List<ContentVersion> flat = [
            SELECT Id, ReasonForChange, VersionData
            FROM ContentVersion
            WHERE
                ContentDocumentId = :docId
                AND ReasonForChange = 'FLATTENED_PDF'
        ];
        System.assertEquals(
            1,
            flat.size(),
            'Exactly one flattened version expected'
        );
        System.assertEquals(
            'FLATTENED',
            flat[0].VersionData.toString(),
            'Flattened version should hold the mocked S3 body'
        );

        System.assert(
            PdfFlattenQueueable.processedInTx.contains(flat[0].Id),
            'Inserted flat CV should be tracked in processedInTx'
        );
    }

    @isTest
    static void failurePath_doesNotInsertFlatVersion_andDoesNotThrow() {
        Id parentId = createPfParent();
        ContentVersion cv = uploadPdf(parentId, 500);

        Test.setMock(HttpCalloutMock.class, new FailingLambdaMock());
        Test.startTest();
        System.enqueueJob(new PdfFlattenQueueable(new List<Id>{ cv.Id }));
        Test.stopTest();

        Id docId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ]
        .ContentDocumentId;
        Integer flattenedCount = [
            SELECT COUNT()
            FROM ContentVersion
            WHERE
                ContentDocumentId = :docId
                AND ReasonForChange = 'FLATTENED_PDF'
        ];
        System.assertEquals(
            0,
            flattenedCount,
            'Lambda failure should produce no flattened version'
        );
    }

    @isTest
    static void isAllowedParent_acceptsKnownPfObject_rejectsNull() {
        Id parentId = createPfParent();
        System.assertEquals(
            true,
            PdfFlattenQueueable.isAllowedParent(parentId),
            'Load_Identifier__c parent must be in the allowlist'
        );
        System.assertEquals(
            false,
            PdfFlattenQueueable.isAllowedParent(null),
            'Null parent must NOT be in the allowlist'
        );
    }
}