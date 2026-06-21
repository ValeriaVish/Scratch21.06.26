@isTest
private class CarInsuranceFeedbackServiceTest {
    private static Offer__c buildOffer() {
        Account hh = new Account(
            Name = 'Test HH FB',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert hh;
        Contact c = new Contact(
            FirstName = 'cust',
            LastName = 'ab',
            AccountId = hh.Id,
            National_ID__c = '203022264',
            Birthdate = Date.newInstance(1992, 5, 8),
            ID_Issue_Date__c = Date.newInstance(2020, 12, 17),
            RecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId()
        );
        insert c;
        Offer__c o = new Offer__c(
            Client__c = hh.Id,
            Insured_Person__c = c.Id,
            Vehicle_Number__c = '57842503'
        );
        insert o;
        return o;
    }

    private static void postPayload(String body) {
        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/CarInsuranceFeedbackService';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    @isTest
    static void receiveCarInsurancePdf_success_attachesPdfAndLinksToOffer() {
        Offer__c offer = buildOffer();
        String pdfBase64 = EncodingUtil.base64Encode(
            Blob.valueOf('%PDF-1.4 fake pdf body')
        );
        Map<String, Object> body = new Map<String, Object>{
            'offerId' => offer.Id,
            'pdfBase64' => pdfBase64,
            'fileName' => 'quote.pdf'
        };
        postPayload(JSON.serialize(body));

        Test.startTest();
        CarInsuranceFeedbackService.FeedbackResponse out = CarInsuranceFeedbackService.receiveCarInsurancePdf();
        Test.stopTest();

        System.assertEquals(true, out.success, 'Expected success');
        System.assertEquals(200, RestContext.response.statusCode);
        System.assertNotEquals(null, out.contentDocumentId);

        List<ContentDocumentLink> links = [
            SELECT Id, ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :offer.Id
        ];
        System.assertEquals(
            1,
            links.size(),
            'Exactly one file must be linked to the Offer'
        );
        System.assertEquals(out.contentDocumentId, links[0].ContentDocumentId);

        Offer__c reloaded = [
            SELECT Car_Insurance_Result__c
            FROM Offer__c
            WHERE Id = :offer.Id
        ];
        System.assert(
            reloaded.Car_Insurance_Result__c != null &&
                reloaded.Car_Insurance_Result__c.contains('quote.pdf'),
            'Offer must log the received file name'
        );
    }

    @isTest
    static void receiveCarInsurancePdf_missingFields_returns400() {
        postPayload('{"offerId":""}');
        CarInsuranceFeedbackService.FeedbackResponse out = CarInsuranceFeedbackService.receiveCarInsurancePdf();
        System.assertEquals(false, out.success);
        System.assertEquals(400, RestContext.response.statusCode);
    }

    @isTest
    static void receiveCarInsurancePdf_offerNotFound_returns404() {
        String pdfBase64 = EncodingUtil.base64Encode(Blob.valueOf('fake'));
        postPayload(
            '{"offerId":"a0vAe000000000xAAA","pdfBase64":"' + pdfBase64 + '"}'
        );
        CarInsuranceFeedbackService.FeedbackResponse out = CarInsuranceFeedbackService.receiveCarInsurancePdf();
        System.assertEquals(false, out.success);
        System.assertEquals(404, RestContext.response.statusCode);
    }

    @isTest
    static void receiveCarInsurancePdf_emptyBody_returns400() {
        postPayload('');
        CarInsuranceFeedbackService.FeedbackResponse out = CarInsuranceFeedbackService.receiveCarInsurancePdf();
        System.assertEquals(false, out.success);
        System.assertEquals(400, RestContext.response.statusCode);
    }

    @isTest
    static void receiveCarInsurancePdf_appendsPdfExtensionWhenMissing() {
        Offer__c offer = buildOffer();
        String pdfBase64 = EncodingUtil.base64Encode(Blob.valueOf('fake'));
        Map<String, Object> body = new Map<String, Object>{
            'offerId' => offer.Id,
            'pdfBase64' => pdfBase64,
            'fileName' => 'noext'
        };
        postPayload(JSON.serialize(body));

        Test.startTest();
        CarInsuranceFeedbackService.FeedbackResponse out = CarInsuranceFeedbackService.receiveCarInsurancePdf();
        Test.stopTest();

        System.assert(out.success);
        ContentVersion cv = [
            SELECT Title, PathOnClient
            FROM ContentVersion
            WHERE Id IN (
                SELECT LatestPublishedVersionId
                FROM ContentDocument
                WHERE Id = :out.contentDocumentId
            )
            LIMIT 1
        ];
        System.assert(
            cv.Title.endsWith('.pdf'),
            'File title must end with .pdf even when caller forgot the extension'
        );
    }
}