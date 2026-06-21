public without sharing class LackOfClaimsController {
    private static final String ENDPOINT_PATH = '/get_car_insurance';
    private static final Date DEFAULT_BIRTHDATE = Date.newInstance(1990, 12, 31);
    private static final Date DEFAULT_ISSUE_DATE = Date.newInstance(2020, 1, 1);

    public class LackOfClaimsResult {
        @AuraEnabled public Boolean success;
        @AuraEnabled public Boolean pending;
        @AuraEnabled public Integer statusCode;
        @AuraEnabled public String errorMessage;
        @AuraEnabled public Id contentDocumentId;
        @AuraEnabled public String fileName;
    }

    @AuraEnabled
    public static LackOfClaimsResult requestLackOfClaims(
        Id offerId,
        String idNumber,
        String birthDate,
        String fullName,
        String issueDate,
        String carNumber
    ) {
        if (offerId == null) {
            throw new AuraHandledException('Offer Id is required');
        }

        Get_Car_Insurance_Settings__c settings = Get_Car_Insurance_Settings__c.getOrgDefaults();

        User currentUser = [SELECT ProFin__HB_Agent_ID__c FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];

        Map<String, Object> payload = new Map<String, Object>{
            'idNumber' => idNumber,
            'birthDate' => birthDate,
            'full_name' => fullName,
            'issueDate' => issueDate,
            'car_number' => carNumber,
            'agency_id' => currentUser.ProFin__HB_Agent_ID__c,
            'offerId' => offerId
        };

        LackOfClaimsResult result = new LackOfClaimsResult();
        try {
            String apiKey = settings?.API_Key__c;
            String basicAuth = settings?.Basic_Auth_Header__c;

            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:Get_Car_Insurance_API' + ENDPOINT_PATH);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            if (String.isNotBlank(apiKey)) {
                req.setHeader('X-API-Key', apiKey);
            }
            if (String.isNotBlank(basicAuth)) {
                req.setHeader('Authorization', 'Basic ' + basicAuth);
            }
            req.setTimeout(60000);
            req.setBody(JSON.serialize(payload));

            HttpResponse res = new Http().send(req);
            result.statusCode = res.getStatusCode();

            if (res.getStatusCode() < 200 || res.getStatusCode() >= 300) {
                result.success = false;
                result.errorMessage =
                    'API returned HTTP ' +
                    res.getStatusCode() +
                    ': ' +
                    res.getBody()?.abbreviate(300);
                return result;
            }

            // Detect async acknowledgement: HTTP 202 or JSON body signalling
            // the API is still processing. PDF arrives via polling.
            String responseBody = res.getBody();
            if (res.getStatusCode() == 202 || isAsyncAck(responseBody)) {
                System.enqueueJob(new LackOfClaimsPollerQueueable(offerId, carNumber, 0));
                result.success = true;
                result.pending = true;
                result.fileName = '';
                return result;
            }

            // Try to extract PDF from the response
            Blob pdfBlob = extractPdf(res);
            if (pdfBlob == null) {
                result.success = false;
                result.errorMessage = 'לא ניתן לחלץ קובץ מהתשובה. תשובת ה-API: ' + responseBody?.abbreviate(300);
                return result;
            }

            String docFileName = 'העדר_תביעות_' + carNumber + '.pdf';
            Id contentDocId = attachFileToOffer(offerId, pdfBlob, docFileName);

            result.success = true;
            result.contentDocumentId = contentDocId;
            result.fileName = docFileName;
        } catch (Exception e) {
            result.success = false;
            result.errorMessage = e.getMessage();
        }
        return result;
    }

    // Returns true when the API acknowledged the request asynchronously.
    // Detects: message contains 'processing started', OR status=pending/processing.
    // The previous || msg.contains('started') was too broad — any message with
    // the word 'started' (e.g. 'export started') would discard a real PDF response.
    @TestVisible private static Boolean isAsyncAck(String body) {
        if (String.isBlank(body)) return false;
        try {
            Map<String, Object> j = (Map<String, Object>) JSON.deserializeUntyped(body);
            String msg = String.valueOf(j.get('message') ?? '').toLowerCase();
            String status = String.valueOf(j.get('status') ?? '').toLowerCase();
            return msg.contains('processing started')
                || status == 'pending'
                || status == 'processing';
        } catch (Exception e) {
            return false;
        }
    }

    // Attempts to extract a PDF Blob from the HTTP response.
    // Handles three formats:
    //   1. JSON body with a pdfBase64 field
    //   2. Body that is itself a base64 string
    //   3. Raw binary body (Blob directly)
    @TestVisible public static Blob extractPdf(HttpResponse res) {
        String contentType = res.getHeader('Content-Type');
        Boolean looksLikeBinaryPdf =
            contentType != null &&
            (contentType.containsIgnoreCase('application/pdf') ||
                contentType.containsIgnoreCase('application/octet-stream'));

        if (looksLikeBinaryPdf) {
            return res.getBodyAsBlob();
        }

        String body = res.getBody();
        if (String.isBlank(body)) {
            return null;
        }

        // Try JSON with pdfBase64 field
        String b64FromJson = null;
        try {
            Map<String, Object> jsonBody = (Map<String, Object>) JSON.deserializeUntyped(body);
            String b64 = (String) jsonBody.get('pdfBase64');
            if (b64 == null) b64 = (String) jsonBody.get('pdf_base64');
            if (b64 == null) b64 = (String) jsonBody.get('file');
            if (String.isNotBlank(b64)) {
                b64FromJson = b64.trim().replaceAll('\\s', '');
            }
        } catch (Exception e) {
            // Not JSON — fall through
        }
        if (b64FromJson != null) {
            return EncodingUtil.base64Decode(b64FromJson);
        }

        // Try body as raw base64
        try {
            Blob decoded = EncodingUtil.base64Decode(body.trim());
            // Validate PDF magic bytes (%PDF-)
            String prefix = EncodingUtil.base64Encode(decoded).substring(0, 8);
            Blob prefixBlob = EncodingUtil.base64Decode(prefix);
            String magic = prefixBlob.toString();
            if (magic.startsWith('%PDF')) {
                return decoded;
            }
        } catch (Exception e) {
            // Not decodable base64
        }

        return null;
    }

    public static Id attachFileToOffer(Id offerId, Blob pdfBlob, String fileName) {
        ContentVersion cv = new ContentVersion(
            Title = fileName,
            PathOnClient = fileName,
            VersionData = pdfBlob,
            Origin = 'H'
        );
        insert cv;

        Id contentDocumentId = [
            SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1
        ].ContentDocumentId;

        try {
            insert new ContentDocumentLink(
                ContentDocumentId = contentDocumentId,
                LinkedEntityId = offerId,
                ShareType = 'V',
                Visibility = 'AllUsers'
            );
        } catch (DmlException e) {
            if (e.getMessage().contains('DUPLICATE_VALUE')) {
                return contentDocumentId; // already linked
            }
            // ShareType 'V' requires Enhanced File Sharing; fall back to 'I' (Inferred)
            insert new ContentDocumentLink(
                ContentDocumentId = contentDocumentId,
                LinkedEntityId = offerId,
                ShareType = 'I'
            );
        }
        return contentDocumentId;
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getOfferContactData(Id offerId) {
        List<ProFin__Offer__c> offers = [
            SELECT
                Id,
                ProFin__Insured_Person__c,
                ProFin__Insured_Person__r.FirstName,
                ProFin__Insured_Person__r.LastName,
                ProFin__Insured_Person__r.ProFin__National_ID__c,
                ProFin__Insured_Person__r.Birthdate,
                ProFin__Insured_Person__r.ProFin__ID_Issue_Date__c,
                ProFin__Lead__c,
                ProFin__Lead__r.ProFin__Insured_Person__c,
                ProFin__Lead__r.ProFin__Insured_Person__r.FirstName,
                ProFin__Lead__r.ProFin__Insured_Person__r.LastName,
                ProFin__Lead__r.ProFin__Insured_Person__r.ProFin__National_ID__c,
                ProFin__Lead__r.ProFin__Insured_Person__r.Birthdate,
                ProFin__Lead__r.ProFin__Insured_Person__r.ProFin__ID_Issue_Date__c
            FROM ProFin__Offer__c
            WHERE Id = :offerId
            LIMIT 1
        ];
        if (offers.isEmpty()) return new Map<String, Object>();

        ProFin__Offer__c o = offers[0];

        // Prefer direct Contact; fall back to Contact via Lead (Finance_Consult__c)
        Contact c = null;
        if (o.ProFin__Insured_Person__c != null) {
            c = o.ProFin__Insured_Person__r;
        } else if (o.ProFin__Lead__c != null && o.ProFin__Lead__r?.ProFin__Insured_Person__c != null) {
            c = o.ProFin__Lead__r.ProFin__Insured_Person__r;
        }

        if (c == null) return new Map<String, Object>();

        return new Map<String, Object>{
            'idNumber' => c.ProFin__National_ID__c,
            'birthDate' => (c.Birthdate != null && c.Birthdate != DEFAULT_BIRTHDATE) ? formatDate(c.Birthdate) : '',
            'issueDate' => (c.ProFin__ID_Issue_Date__c != null && c.ProFin__ID_Issue_Date__c != DEFAULT_ISSUE_DATE) ? formatDate(c.ProFin__ID_Issue_Date__c) : '',
            'fullName' => joinName(c.FirstName, c.LastName)
        };
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getLackOfClaimsFiles(Id offerId) {
        List<Map<String, Object>> result = new List<Map<String, Object>>();
        for (ContentDocumentLink cdl : [
            SELECT ContentDocument.Id,
                   ContentDocument.Title,
                   ContentDocument.LatestPublishedVersionId,
                   ContentDocument.ContentSize,
                   ContentDocument.CreatedDate
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :offerId
              AND ContentDocument.Title LIKE 'העדר_תביעות_%'
            ORDER BY ContentDocument.CreatedDate DESC
        ]) {
            result.add(new Map<String, Object>{
                'documentId'  => cdl.ContentDocument.Id,
                'versionId'   => cdl.ContentDocument.LatestPublishedVersionId,
                'title'       => cdl.ContentDocument.Title,
                'downloadUrl' => '/sfc/servlet.shepherd/version/download/' + cdl.ContentDocument.LatestPublishedVersionId,
                'createdDate' => cdl.ContentDocument.CreatedDate
            });
        }
        return result;
    }

    @TestVisible private static String formatDate(Date d) {
        String dd = String.valueOf(d.day()).leftPad(2, '0');
        String mm = String.valueOf(d.month()).leftPad(2, '0');
        return dd + '/' + mm + '/' + String.valueOf(d.year());
    }

    @TestVisible private static String joinName(String first, String last) {
        List<String> parts = new List<String>();
        if (String.isNotBlank(first)) parts.add(first);
        if (String.isNotBlank(last)) parts.add(last);
        return String.join(parts, ' ');
    }
}