@RestResource(urlMapping='/InsightsService')
global with sharing class InsightsService {
    @HttpPost
    global static String InsightsServiceJSON() {
        try {
            RestRequest req = RestContext.request;
            if (req != null && req.requestBody != null) {
                JSON.deserializeUntyped(req.requestBody.toString());
            }
            return 'Deprecated!';
        } catch (Exception e) {
            return '';
        }
    }
}