public without sharing class GetCarInsuranceController {
    @TestVisible
    private static final String ENDPOINT_PATH = '/get_car_insurance';

    public class GetCarInsuranceResult {
        @AuraEnabled
        public Boolean success;
        @AuraEnabled
        public Integer statusCode;
        @AuraEnabled
        public String responseBody;
        @AuraEnabled
        public String errorMessage;
    }

    @AuraEnabled
    public static GetCarInsuranceResult callGetCarInsurance(Id offerId) {
        if (offerId == null) {
            throw new AuraHandledException('Offer Id is required');
        }

        List<Offer__c> offers = [
            SELECT
                Id,
                Vehicle_Number__c,
                Insured_Person__c,
                Insured_Person__r.FirstName,
                Insured_Person__r.LastName,
                Insured_Person__r.National_ID__c,
                Insured_Person__r.Birthdate,
                Insured_Person__r.ID_Issue_Date__c
            FROM Offer__c
            WHERE Id = :offerId
            LIMIT 1
        ];
        if (offers.isEmpty()) {
            throw new AuraHandledException('Offer not found');
        }
        Offer__c offer = offers[0];
        Contact insured = offer.Insured_Person__r;

        List<String> missing = new List<String>();
        if (offer.Insured_Person__c == null) {
            missing.add('Insured Person');
        } else {
            if (String.isBlank(insured.National_ID__c)) {
                missing.add('National ID');
            }
            if (insured.Birthdate == null) {
                missing.add('Birthdate');
            }
            if (insured.ID_Issue_Date__c == null) {
                missing.add('ID Issue Date');
            }
            if (
                String.isBlank(insured.FirstName) &&
                String.isBlank(insured.LastName)
            ) {
                missing.add('Full Name');
            }
        }
        if (String.isBlank(offer.Vehicle_Number__c)) {
            missing.add('Vehicle Number');
        }
        if (!missing.isEmpty()) {
            throw new AuraHandledException(
                'Missing required fields: ' + String.join(missing, ', ')
            );
        }

        String fullName = String.join(
            new List<String>{
                insured.FirstName == null ? '' : insured.FirstName,
                insured.LastName == null ? '' : insured.LastName
            },
            ' '
        ).trim();

        Map<String, Object> payload = new Map<String, Object>{
            'idNumber' => insured.National_ID__c,
            'birthDate' => formatDateDDMMYYYY(insured.Birthdate),
            'full_name' => fullName,
            'issueDate' => formatDateDDMMYYYY(insured.ID_Issue_Date__c),
            'car_number' => offer.Vehicle_Number__c,
            // Round-trip correlation: external service echoes offerId back
            // when POSTing the PDF to CarInsuranceFeedbackService so we
            // attach the file to the right Offer record.
            'offerId' => offerId
        };

        GetCarInsuranceResult result = new GetCarInsuranceResult();
        try {
            Get_Car_Insurance_Settings__c settings = Get_Car_Insurance_Settings__c.getOrgDefaults();
            String apiKey = (settings == null) ? null : settings.API_Key__c;
            String basicAuth = (settings == null)
                ? null
                : settings.Basic_Auth_Header__c;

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
            result.responseBody = res.getBody();
            result.success = (res.getStatusCode() >= 200 &&
            res.getStatusCode() < 300);

            persistResultOnOffer(
                offerId,
                result.statusCode,
                result.responseBody,
                payload
            );
        } catch (Exception e) {
            result.success = false;
            result.errorMessage = e.getMessage();
            persistResultOnOffer(
                offerId,
                null,
                'Callout error: ' + e.getMessage(),
                payload
            );
        }
        return result;
    }

    private static void persistResultOnOffer(
        Id offerId,
        Integer statusCode,
        String body,
        Map<String, Object> requestPayload
    ) {
        String header =
            '=== ' +
            System.now().format('yyyy-MM-dd HH:mm:ss', 'Asia/Jerusalem') +
            ' | status=' +
            (statusCode == null ? 'N/A' : String.valueOf(statusCode)) +
            ' ===\nRequest: ' +
            JSON.serialize(requestPayload) +
            '\nResponse: ';
        String combined = header + (body == null ? '' : body);
        if (combined.length() > 32768) {
            combined = combined.substring(0, 32768);
        }
        try {
            update new Offer__c(Id = offerId, Car_Insurance_Result__c = combined);
        } catch (DmlException e) {
            System.debug(
                LoggingLevel.ERROR,
                'GetCarInsuranceController.persistResultOnOffer DML failed: ' +
                e.getMessage()
            );
        }
    }

    private static String formatDateDDMMYYYY(Date d) {
        if (d == null) {
            return null;
        }
        String dd = String.valueOf(d.day());
        if (dd.length() == 1) {
            dd = '0' + dd;
        }
        String mm = String.valueOf(d.month());
        if (mm.length() == 1) {
            mm = '0' + mm;
        }
        return dd + '/' + mm + '/' + String.valueOf(d.year());
    }
}