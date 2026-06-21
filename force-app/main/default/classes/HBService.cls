@RestResource(urlMapping='/HBService')
global with sharing class HBService {
    @HttpPost
    global static String HBServiceJSON() {
        try {
            String jsonString = RestContext.request.requestBody.toString();
            HarHabituchWrapper.HarHabituchPayload payload = (HarHabituchWrapper.HarHabituchPayload) JSON.deserialize(
                jsonString,
                HarHabituchWrapper.HarHabituchPayload.class
            );
            System.Debug(payload);
            String logRecordId = payload.logRecordId;

            List<Load_Identifier__c> logs = [
                SELECT Id, Name
                FROM Load_Identifier__c
                WHERE Id = :payload.logRecordId
            ];

            if (logs.isEmpty()) {
                return 'log id not found!.';
            }

            Load_Identifier__c log = logs[0];

            HarHabitohInsertionController job = new HarHabitohInsertionController(
                log,
                payload.recordId,
                payload.policies
            );
            Id jobId = System.enqueueJob(job);
            return 'Batch processing started successfully. Batch Job ID: ' +
                jobId;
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