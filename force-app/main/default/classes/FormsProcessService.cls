/**
 * @description Service for Form_Process__c CRUD operations
 */
public with sharing class FormsProcessService {
    /**
     * @description Create a new Form Process record
     * @param operationId Operation__c ID
     * @param insuredPersonId Contact ID of insured person
     * @return Form_Process__c Newly created record
     */
    public Form_Process__c createFormProcess(
        Id operationId,
        Id insuredPersonId
    ) {
        Form_Process__c fp = new Form_Process__c(
            Operation__c = operationId,
            Insured_Person__c = insuredPersonId,
            Status__c = 'New'
        );
        insert fp;
        return fp;
    }

    /**
     * @description Update Form Process with completed status and form URL
     * @param formProcessId Form_Process__c ID
     * @param formUrl URL returned from 2Team API
     */
    public void markCompleted(Id formProcessId, String formUrl) {
        Form_Process__c fp = new Form_Process__c(
            Id = formProcessId,
            Status__c = 'Completed',
            Form_URL__c = formUrl,
            Error_Message__c = null
        );
        update fp;
    }

    /**
     * @description Update Form Process with error status and message
     * @param formProcessId Form_Process__c ID
     * @param errorMessage Error details
     */
    public void markError(Id formProcessId, String errorMessage) {
        Form_Process__c fp = new Form_Process__c(
            Id = formProcessId,
            Status__c = 'Error',
            Error_Message__c = errorMessage
        );
        update fp;
    }

    /**
     * @description Get Form Processes for an operation
     * @param operationId Operation__c ID
     * @return List<Form_Process__c> Form processes ordered by creation date
     */
    public List<Form_Process__c> getFormProcesses(Id operationId) {
        return [
            SELECT
                Id,
                Name,
                Insured_Person__c,
                Insured_Person__r.Name,
                Status__c,
                Form_URL__c,
                Error_Message__c,
                CreatedDate
            FROM Form_Process__c
            WHERE Operation__c = :operationId
            ORDER BY CreatedDate DESC
        ];
    }
}