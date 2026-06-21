@RestResource(urlMapping='/AroyaService/*')
global with sharing class AroyaService {
    @HttpPost
    global static String AroyaServiceJSON() {
        try {
            String endpoint = RestContext.request.requestURI.substringAfter(
                '/AroyaService/'
            );
            RestContext.response.statusCode = 200;
            String jsonString = RestContext.request.requestBody.toString();
            String response = '';
            if (endpoint == 'balance') {
                response = handleBalance(jsonString);
                RestContext.response.responseBody = Blob.valueOf(response);
                return response;
            } else if (endpoint == 'insight') {
                RestContext.response.responseBody = Blob.valueOf(response);
                response = handleInsight(jsonString);
                return response;
            } else {
                RestContext.response.statusCode = 404;
                response = 'נתיב לא מוכר !';
            }
            return response;
        } catch (Exception e) {
            RestContext.response.statusCode = 500;
            RestContext.response.responseBody = Blob.valueOf(
                'Error: ' + e.getMessage()
            );
            System.debug('Exception: ' + e);
            return 'Error: ' + e.getMessage();
        }
    }

    private static string handleBalance(String jsonString) {
        AroyaWrapper.BalancePayload payload = (AroyaWrapper.BalancePayload) JSON.deserialize(
            jsonString,
            AroyaWrapper.BalancePayload.class
        );
        AroyaController job = new AroyaController(payload, null);
        Id jobId = System.enqueueJob(job);
        return 'Batch processing started successfully. Batch Job ID: ' + jobId;
    }

    private static string handleInsight(String jsonString) {
        AroyaWrapper.InsightPayload payload = (AroyaWrapper.InsightPayload) JSON.deserialize(
            jsonString,
            AroyaWrapper.InsightPayload.class
        );
        AroyaController job = new AroyaController(null, payload);
        Id jobId = System.enqueueJob(job);
        return 'Batch processing started successfully. Batch Job ID: ' + jobId;
    }
}