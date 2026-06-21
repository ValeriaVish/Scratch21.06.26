/**
 * @deprecated This class has been replaced by the new Forms architecture.
 * Please use ProFin.FormsController instead.
 *
 * Migration path:
 * - FormsController.createFormProcess() replaces submitFormJob() + pollFormsJob()
 * - FormsController.saveOperationFormsData() for saving operation snapshots
 * - FormsApiService for direct API calls
 *
 * This class will be maintained for backward compatibility but will not receive new features.
 * Planned removal: Version 2.0.0
 */
public class FillFormsController {
    /**
     * @deprecated Use FormsController.saveOperationFormsData() instead
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> getOperationData(Id operationId) {
        // Query operations, related leads, and policies
        // Build and return JSON-ready structure
        Map<String, Object> body = new Map<String, Object>();

        List<Operation__c> operations = [
            SELECT
                Id,
                Name,
                Insured_Person__c,
                Finance_Consult__c,
                Life_Policy__c,
                Operation_Type__c,
                Status__c
            FROM Operation__c
            WHERE Id = :operationId
            LIMIT 1
        ];

        if (operations.isEmpty()) {
            return null;
        }

        Operation__c operation = operations[0];

        return body;
    }

    /**
     * @deprecated Use FormsController.createFormProcess() instead, which handles both
     * submission and polling automatically. For direct API calls, use FormsApiService.submitFormJob()
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> submitFormJob(
        Map<String, Object> payload,
        String userId
    ) {
        String url = 'callout:ProFin__Easydoc_API_Getaway/twoteam/forms';
        payload.put('user_id', userId);
        String requestBody = JSON.serialize(payload);

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(requestBody);
        req.setTimeout(60000);

        Http http = new Http();
        HttpResponse res = http.send(req);
        Map<String, Object> response = new Map<String, Object>();

        if (res.getStatusCode() == 202) {
            // Async started
            Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
                res.getBody()
            );
            response.put('pending', true);
            response.put('job_id', resp.get('job_id'));
            response.put('status', resp.get('status'));
            return response;
        } else if (res.getStatusCode() == 422) {
            response.put('error', 'Validation (422)');
            response.put('body', res.getBody());
            return response;
        }
        response.put('error', res.getBody());
        return response;
    }

    /**
     * @deprecated Use FormsController.createFormProcess() which handles polling automatically.
     * For direct API calls, use FormsApiService.pollFormJob()
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> pollFormsJob(String jobId) {
        // Step 2: Poll status endpoint
        String url = 'callout:ProFin__Easydoc_API_Getaway/twoteam/forms/jobs';
        Map<String, Object> body = new Map<String, Object>{ 'job_id' => jobId };

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(body));
        req.setTimeout(60000);

        Http http = new Http();
        HttpResponse res = http.send(req);

        Map<String, Object> resp;
        if (res.getStatusCode() == 200) {
            resp = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            String status = (String) resp.get('status');
            Boolean done = (status == 'done');
            resp.put('done', done);
        } else {
            resp = new Map<String, Object>{ 'error' => res.getBody() };
            Boolean isError = false;
            resp.put('isError', isError);
        }
        return resp;
    }
}