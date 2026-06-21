/**
 * @description Service for 2Team Forms API HTTP calls
 * Replaces the deprecated FillFormsController with better architecture and error handling.
 * @see FillFormsController (deprecated - maintained for reference only)
 */
public with sharing class FormsApiService {
    private static final String FORMS_ENDPOINT = 'callout:ProFin__Easydoc_API_Getaway/twoteam/forms';
    private static final String JOBS_ENDPOINT = 'callout:ProFin__Easydoc_API_Getaway/twoteam/forms/jobs';

    public class FormJobResult {
        public Boolean success;
        public String jobId;
        public String status;
        public String formUrl; // For immediate (200) response
        public String errorMessage;
    }

    public class FormPollResult {
        public Boolean done;
        public String status;
        public String formUrl;
        public Boolean isError;
        public String errorMessage;
    }

    /**
     * @description Submit form generation job to 2Team API
     * @param payload Form payload (policies + client)
     * @param userId User ID for API tracking
     * @return FormJobResult with job_id for polling
     */
    public FormJobResult submitFormJob(
        Map<String, Object> payload,
        String userId
    ) {
        FormJobResult result = new FormJobResult();

        try {
            // Wrap payload in 'body' structure to match backend requirements
            Map<String, Object> requestPayload = new Map<String, Object>();
            requestPayload.put('body', payload);
            requestPayload.put('user_id', userId);
            String requestBody = JSON.serialize(requestPayload);

            System.debug(
                '### [FormsApiService.submitFormJob] WRAPPED REQUEST BODY LENGTH: ' +
                requestBody.length()
            );
            System.debug(
                '### [FormsApiService.submitFormJob] REQUEST STRUCTURE: {body: {...}, user_id: ...}'
            );
            System.debug(requestBody);

            HttpRequest req = new HttpRequest();
            req.setEndpoint(FORMS_ENDPOINT);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody(requestBody);
            req.setTimeout(60000);

            // Debug: Log the actual request details before sending
            System.debug(
                '### [FormsApiService.submitFormJob] === ACTUAL HTTP REQUEST ==='
            );
            System.debug(
                '### [FormsApiService.submitFormJob] ENDPOINT: ' +
                req.getEndpoint()
            );
            System.debug(
                '### [FormsApiService.submitFormJob] METHOD: ' + req.getMethod()
            );
            System.debug(
                '### [FormsApiService.submitFormJob] HEADERS: Content-Type=' +
                req.getHeader('Content-Type')
            );
            System.debug(
                '### [FormsApiService.submitFormJob] BODY LENGTH: ' +
                req.getBody().length()
            );
            System.debug(
                '### [FormsApiService.submitFormJob] ACTUAL BODY SENT TO AWS:'
            );
            System.debug(req.getBody());
            System.debug(
                '### [FormsApiService.submitFormJob] === END REQUEST ==='
            );

            Http http = new Http();
            HttpResponse res = http.send(req);

            System.debug(
                '### [FormsApiService.submitFormJob] RESPONSE STATUS: ' +
                res.getStatusCode()
            );
            System.debug(
                '### [FormsApiService.submitFormJob] RESPONSE BODY: ' +
                res.getBody()
            );

            if (res.getStatusCode() == 200) {
                // Synchronous completion - form URL returned immediately
                Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                result.success = true;
                result.formUrl = (String) resp.get('form_url');
                result.status = 'completed';
                System.debug(
                    '### [FormsApiService.submitFormJob] SUCCESS - Immediate form URL received'
                );
            } else if (res.getStatusCode() == 202) {
                // Async job started successfully
                Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                result.success = true;
                result.jobId = (String) resp.get('job_id');
                result.status = (String) resp.get('status');
                System.debug(
                    '### [FormsApiService.submitFormJob] SUCCESS - Async job started, job_id: ' +
                    result.jobId
                );
            } else if (res.getStatusCode() == 422) {
                result.success = false;
                result.errorMessage =
                    'Validation error (422): ' + res.getBody();
            } else {
                result.success = false;
                result.errorMessage =
                    'HTTP ' +
                    res.getStatusCode() +
                    ': ' +
                    res.getBody();
            }
        } catch (Exception e) {
            result.success = false;
            result.errorMessage = 'Exception: ' + e.getMessage();
        }

        return result;
    }

    /**
     * @description Poll job status from 2Team API
     * @param jobId Job ID returned from submitFormJob
     * @return FormPollResult with status and form URL (when done)
     */
    public FormPollResult pollFormJob(String jobId) {
        FormPollResult result = new FormPollResult();

        try {
            Map<String, Object> body = new Map<String, Object>{
                'job_id' => jobId
            };

            HttpRequest req = new HttpRequest();
            req.setEndpoint(JOBS_ENDPOINT);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody(JSON.serialize(body));
            req.setTimeout(60000);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                String status = (String) resp.get('status');
                result.status = status;
                result.done = (status == 'done');
                result.isError = false;

                // When done, result contains the form URL
                if (result.done) {
                    result.formUrl = (String) resp.get('result');
                }
            } else {
                result.isError = true;
                result.errorMessage =
                    'HTTP ' +
                    res.getStatusCode() +
                    ': ' +
                    res.getBody();
            }
        } catch (Exception e) {
            result.isError = true;
            result.errorMessage = 'Exception: ' + e.getMessage();
        }

        return result;
    }
}