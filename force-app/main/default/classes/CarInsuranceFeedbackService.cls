/**
 * Inbound REST endpoint for the external get_car_insurance service to deliver
 * the generated PDF quote back to Salesforce. Mirrors the auth/exposure
 * pattern of [[HarHabituchService]] — the external system authenticates via
 * Salesforce OAuth (Connected App) and POSTs JSON with the PDF base64-encoded.
 *
 * URL: /services/apexrest/CarInsuranceFeedbackService
 *
 * Expected body:
 *   {
 *     "offerId":   "a0vAe000009asazIAA",
 *     "pdfBase64": "JVBERi0xLj...",
 *     "fileName":  "car_insurance_quote.pdf"   // optional
 *   }
 */
@RestResource(urlMapping = '/CarInsuranceFeedbackService')
global with sharing class CarInsuranceFeedbackService {
    global class FeedbackPayload {
        public String offerId;
        public String pdfBase64;
        public String fileName;
    }

    global class FeedbackResponse {
        public Boolean success;
        public String message;
        public Id contentDocumentId;
    }

    @HttpPost
    global static FeedbackResponse receiveCarInsurancePdf() {
        FeedbackResponse out = new FeedbackResponse();
        try {
            String body = RestContext.request.requestBody == null
                ? null
                : RestContext.request.requestBody.toString();
            if (String.isBlank(body)) {
                RestContext.response.statusCode = 400;
                out.success = false;
                out.message = 'Empty request body';
                return out;
            }
            FeedbackPayload payload = (FeedbackPayload) JSON.deserialize(
                body,
                FeedbackPayload.class
            );
            if (
                payload == null ||
                String.isBlank(payload.offerId) ||
                String.isBlank(payload.pdfBase64)
            ) {
                RestContext.response.statusCode = 400;
                out.success = false;
                out.message = 'offerId and pdfBase64 are required';
                return out;
            }

            List<Offer__c> offers = [
                SELECT Id
                FROM Offer__c
                WHERE Id = :payload.offerId
                LIMIT 1
            ];
            if (offers.isEmpty()) {
                RestContext.response.statusCode = 404;
                out.success = false;
                out.message = 'Offer not found: ' + payload.offerId;
                return out;
            }

            Blob pdfBlob;
            try {
                pdfBlob = EncodingUtil.base64Decode(payload.pdfBase64);
            } catch (Exception decodeErr) {
                RestContext.response.statusCode = 400;
                out.success = false;
                out.message = 'pdfBase64 is not valid base64: ' +
                    decodeErr.getMessage();
                return out;
            }

            String fileName = String.isBlank(payload.fileName)
                ? 'car_insurance_quote.pdf'
                : payload.fileName;
            if (!fileName.toLowerCase().endsWith('.pdf')) {
                fileName += '.pdf';
            }

            ContentVersion cv = new ContentVersion(
                Title = fileName,
                PathOnClient = fileName,
                VersionData = pdfBlob,
                Origin = 'H'
            );
            insert cv;

            Id contentDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ]
            .ContentDocumentId;

            insert new ContentDocumentLink(
                ContentDocumentId = contentDocumentId,
                LinkedEntityId = payload.offerId,
                ShareType = 'V',
                Visibility = 'AllUsers'
            );

            String header =
                '=== ' +
                System.now().format('yyyy-MM-dd HH:mm:ss', 'Asia/Jerusalem') +
                ' | PDF received: ' +
                fileName +
                ' (ContentDocument ' +
                contentDocumentId +
                ') ===';
            update new Offer__c(
                Id = payload.offerId,
                Car_Insurance_Result__c = header
            );

            RestContext.response.statusCode = 200;
            out.success = true;
            out.message = 'PDF attached to Offer ' + payload.offerId;
            out.contentDocumentId = contentDocumentId;
            return out;
        } catch (Exception e) {
            RestContext.response.statusCode = 500;
            out.success = false;
            out.message = 'Error: ' + e.getMessage();
            System.debug(LoggingLevel.ERROR, e);
            return out;
        }
    }
}