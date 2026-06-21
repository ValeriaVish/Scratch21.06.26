public class ErrorLoggingQueueable implements Queueable {
    private Id loadIdentifierId;
    private String errorMessage;
    private String recordTypeId;

    public ErrorLoggingQueueable(
        Id loadIdentifierId,
        String errorMessage,
        String recordTypeId
    ) {
        this.loadIdentifierId = loadIdentifierId;
        this.errorMessage = errorMessage;
        this.recordTypeId = recordTypeId;
    }

    public void execute(QueueableContext context) {
        try {
            List<Load_Identifier__c> logs = [
                SELECT Id, Name, File_Name__c, Load_Status__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifierId
            ];
            if (logs.isEmpty()) {
                return;
            }
            Load_Identifier__c log = logs[0];
            log.Load_Status__c = 'Failed';
            Input_From_External_System__c inputError = new Input_From_External_System__c();
            inputError.Load_Identifier_Lookup__c = loadIdentifierId;
            inputError.Log__c = errorMessage;
            inputError.Error__c = errorMessage;
            inputError.Failed__c = true;
            inputError.RecordTypeId = recordTypeId;
            insert inputError;
            update log;
        } catch (Exception e) {
            System.debug('Error logging the error record: ' + e.getMessage());
        }
    }
}