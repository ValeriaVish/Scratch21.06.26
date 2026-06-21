public without sharing class ElementaryCalculatorController {
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> carNumberDetails(
        Map<String, Object> payload
    ) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(
                'callout:ProFin__Easydoc_API_Getaway/qualla/bids/cars/vehicleNumberDetails'
            );
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(60000);
            req.setBody(JSON.serialize(payload)); // payload already {carNumber: xxx}

            HttpResponse res = new Http().send(req);
            System.Debug('res: ' + res);
            return (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
        } catch (Exception e) {
            throw new AuraHandledException(
                'Failed to fetch car details: ' + e.getMessage()
            );
        }
    }

    @AuraEnabled(cacheable=false)
    public static Map<String, Object> submitCalculateJob(
        Map<String, Object> formData,
        String userId
    ) {
        // Step 1: Launch job
        String url = 'callout:ProFin__Easydoc_API_Getaway/qualla/bids/cars';
        Map<String, Object> payload = new Map<String, Object>(formData);
        payload.put('source', 'api');
        payload.put('user_id', userId);

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(payload));
        req.setTimeout(60000);

        Http http = new Http();
        HttpResponse res = http.send(req);
        System.Debug('res' + res);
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

    @AuraEnabled(cacheable=false)
    public static Map<String, Object> pollCalculateJob(String jobId) {
        // Step 2: Poll status endpoint
        String url = 'callout:ProFin__Easydoc_API_Getaway/qualla/jobs';
        Map<String, Object> body = new Map<String, Object>{ 'job_id' => jobId };

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(body));
        req.setTimeout(30000);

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