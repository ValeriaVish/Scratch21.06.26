@RestResource(urlMapping='/EasyDocWebhookController')
global class EasyDocWebhookController {
    @HttpPost
    global static String processJSON() {
        try {
            String jsonString = RestContext.request.requestBody.toString();

            Map<String, Object> request = (Map<String, Object>) JSON.deserializeUntyped(
                jsonString
            );
            String logId = (String) request.get('log_id');
            String status = (String) request.get('status');
            String form = (String) request.get('form');
            String profileId = (String) request.get('profile_id');
            Boolean isForm;

            if (form == 'true') {
                isForm = true;
            } else {
                isForm = false;
            }

            PowerOfAttorneyService.easyDocWebhook(logId, status, isForm);
            RestContext.response.statusCode = 200;
            return 'Log Updated successfully. log ID: ' + logId;
        } catch (Exception e) {
            RestContext.response.statusCode = 500;
            RestContext.response.responseBody = Blob.valueOf(
                'Error: ' + e.getMessage()
            );
            System.debug('Exception: ' + e);
            return 'Error: ' + e.getMessage();
        }
    }
}