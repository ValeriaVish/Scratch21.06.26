@RestResource(urlMapping='/HarHabituchService')
global with sharing class HarHabituchService {
    @HttpPost
    global static String processHarHabituch(
        HarHabituchWrapper.HarHabituchPayload payload
    ) {
        try {
            // Debug the incoming data
            List<Load_Identifier__c> logs = [
                SELECT Id, Name
                FROM Load_Identifier__c
                WHERE Id = :payload.logRecordId
            ];

            if (logs.isEmpty()) {
                return 'log id not found!.';
            }

            Load_Identifier__c log = logs[0];

            System.enqueueJob(
                new HarHabitohInsertionController(
                    log,
                    payload.recordId,
                    payload.policies
                )
            );

            return 'Successfully received data and queued for processing.';
        } catch (Exception e) {
            System.debug(e);
            return 'Error: ' + e.getMessage();
        }
    }
}