/**
 * @description Controller for Forms feature - handles LWC interactions
 */
public with sharing class FormsController {
    /**
     * @description Save form data and build snapshots for operation
     * Called from pratCalculator after createOperation() returns
     * @param operationId Operation__c ID
     * @param existedPolicyForm The existed/before-change policy form data (null for New operations)
     * @param newPolicyForm The new/after-change policy form data from pratCalculator
     * @param calculatorResults calculatedPolicy from pratCalculator
     * @param policyType 'Pension' or 'Risk'
     */
    @AuraEnabled
    public static void saveOperationFormsData(
        Id operationId,
        Map<String, Object> existedPolicyForm,
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        String policyType
    ) {
        try {
            // 1. Get operation to find policy/contact IDs
            Operation__c op = [
                SELECT Id, Life_Policy__c, Insured_Person__c, Operation_Type__c
                FROM Operation__c
                WHERE Id = :operationId
                LIMIT 1
            ];

            // 2. Build snapshots via service (queries SF)
            FormsSnapshotService snapshotService = new FormsSnapshotService();
            FormsSnapshotService.SnapshotResult snapshots = snapshotService.buildSnapshots(
                op.Life_Policy__c,
                op.Insured_Person__c,
                op.Operation_Type__c,
                policyType,
                newPolicyForm,
                calculatorResults,
                existedPolicyForm
            );

            // 3. Update operation with all data
            op.Existed_Policy_Snapshot_Json__c = snapshots.existedPolicySnapshotJson;
            op.New_Policy_Snapshot_Json__c = snapshots.newPolicySnapshotJson;
            op.Client_Json__c = snapshots.clientJson;
            op.Existed_Policy_Form_Json__c = existedPolicyForm != null
                ? JSON.serialize(existedPolicyForm)
                : null;
            // Embed transfer status into form JSON so FormsPayloadService can read it
            // when assembling the 3-policy transfer payload.
            if (String.isNotBlank(snapshots.transferPolicyStatusId)) {
                newPolicyForm.put(
                    '_transferPolicyStatusId',
                    snapshots.transferPolicyStatusId
                );
            }
            op.New_Policy_Form_Json__c = JSON.serialize(newPolicyForm);
            op.Calculator_Results_Json__c = JSON.serialize(calculatorResults);
            op.Policy_Type__c = policyType;

            update op;
        } catch (Exception e) {
            throw new AuraHandledException(
                'Failed to save operation forms data: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Create form process and submit to 2Team API
     * Called from formsHandler LWC when user clicks "Fill Forms"
     * @param operationId Operation__c ID
     * @return String Form Process ID (callout happens async)
     */
    @AuraEnabled
    public static String createFormProcess(Id operationId) {
        try {
            System.debug(
                '### [FormsController.createFormProcess] START - operationId: ' +
                operationId
            );

            // 1. Get operation with snapshots
            Operation__c op = [
                SELECT
                    Id,
                    Insured_Person__c,
                    New_Policy_Snapshot_Json__c,
                    Existed_Policy_Snapshot_Json__c,
                    Client_Json__c,
                    Policy_Type__c
                FROM Operation__c
                WHERE Id = :operationId
                LIMIT 1
            ];

            System.debug(
                '### [FormsController.createFormProcess] Operation retrieved: ' +
                op.Id
            );
            System.debug(
                '### [FormsController.createFormProcess] Policy Type: ' +
                op.Policy_Type__c
            );
            System.debug(
                '### [FormsController.createFormProcess] Has New Policy JSON: ' +
                !String.isBlank(op.New_Policy_Snapshot_Json__c)
            );
            System.debug(
                '### [FormsController.createFormProcess] Has Client JSON: ' +
                !String.isBlank(op.Client_Json__c)
            );

            // Validate snapshots exist
            if (
                String.isBlank(op.New_Policy_Snapshot_Json__c) ||
                String.isBlank(op.Client_Json__c)
            ) {
                System.debug(
                    '### [FormsController.createFormProcess] ERROR: Missing snapshots!'
                );
                throw new FormsException(
                    'Operation does not have forms data. Please recalculate the operation.'
                );
            }

            // 2. Create Form Process record
            FormsProcessService processService = new FormsProcessService();
            Form_Process__c formProcess = processService.createFormProcess(
                op.Id,
                op.Insured_Person__c
            );
            System.debug(
                '### [FormsController.createFormProcess] Form Process created: ' +
                formProcess.Id
            );

            // 3. Submit to API asynchronously (can't mix DML and HTTP callout)
            System.debug(
                '### [FormsController.createFormProcess] Launching async job...'
            );
            submitFormJobAsync(formProcess.Id, operationId);
            System.debug(
                '### [FormsController.createFormProcess] Async job launched'
            );

            System.debug(
                '### [FormsController.createFormProcess] SUCCESS - returning Form Process ID: ' +
                formProcess.Id
            );
            return formProcess.Id;
        } catch (Exception e) {
            System.debug(
                '### [FormsController.createFormProcess] EXCEPTION: ' +
                e.getMessage()
            );
            System.debug(
                '### [FormsController.createFormProcess] Stack trace: ' +
                e.getStackTraceString()
            );
            throw new AuraHandledException(
                'Failed to create form process: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Async method to submit form job to 2Team API
     * Separated to avoid mixed DML/Callout exception
     * @param formProcessId Form_Process__c ID
     * @param operationId Operation__c ID
     */
    @future(callout=true)
    private static void submitFormJobAsync(Id formProcessId, Id operationId) {
        System.debug(
            '### [FormsController.submitFormJobAsync] START - formProcessId: ' +
                formProcessId +
                ', operationId: ' +
                operationId
        );

        try {
            FormsProcessService processService = new FormsProcessService();

            // Get operation with snapshots
            System.debug(
                '### [FormsController.submitFormJobAsync] Querying operation...'
            );
            Operation__c op = [
                SELECT
                    Id,
                    New_Policy_Snapshot_Json__c,
                    Existed_Policy_Snapshot_Json__c,
                    Client_Json__c,
                    Policy_Type__c,
                    Operation_Type__c,
                    New_Policy_Form_Json__c
                FROM Operation__c
                WHERE Id = :operationId
                LIMIT 1
            ];
            System.debug(
                '### [FormsController.submitFormJobAsync] Operation retrieved'
            );

            // Build payload from snapshots
            System.debug(
                '### [FormsController.submitFormJobAsync] Building payload...'
            );
            FormsPayloadService payloadService = new FormsPayloadService();
            Map<String, Object> payload = payloadService.buildPayload(op);
            String payloadJson = JSON.serializePretty(payload);
            System.debug(
                '### [FormsController.submitFormJobAsync] Payload built, size: ' +
                    payloadJson.length() +
                    ' chars'
            );
            System.debug(
                '### [FormsController.submitFormJobAsync] FULL PAYLOAD JSON:'
            );
            System.debug(payloadJson);

            // Submit to 2Team API
            System.debug(
                '### [FormsController.submitFormJobAsync] Calling 2Team API...'
            );
            FormsApiService apiService = new FormsApiService();
            FormsApiService.FormJobResult jobResult = apiService.submitFormJob(
                payload,
                UserInfo.getUserId()
            );
            System.debug(
                '### [FormsController.submitFormJobAsync] API call returned, success: ' +
                jobResult.success
            );
            System.debug(
                '### [FormsController.submitFormJobAsync] Job ID: ' +
                jobResult.jobId
            );
            System.debug(
                '### [FormsController.submitFormJobAsync] Form URL: ' +
                jobResult.formUrl
            );
            System.debug(
                '### [FormsController.submitFormJobAsync] Status: ' +
                jobResult.status
            );

            if (!jobResult.success) {
                System.debug(
                    '### [FormsController.submitFormJobAsync] ERROR: Job submission failed - ' +
                    jobResult.errorMessage
                );
                processService.markError(formProcessId, jobResult.errorMessage);
                return;
            }

            // Check if form URL was returned immediately (HTTP 200)
            if (!String.isBlank(jobResult.formUrl)) {
                System.debug(
                    '### [FormsController.submitFormJobAsync] SUCCESS - Form URL received immediately!'
                );
                processService.markCompleted(formProcessId, jobResult.formUrl);
                System.debug(
                    '### [FormsController.submitFormJobAsync] Form Process marked completed'
                );
                return;
            }

            // Otherwise, poll for async completion (HTTP 202)
            if (String.isBlank(jobResult.jobId)) {
                System.debug(
                    '### [FormsController.submitFormJobAsync] ERROR: No job ID or form URL received'
                );
                processService.markError(
                    formProcessId,
                    'API returned success but no job_id or form_url'
                );
                return;
            }

            System.debug(
                '### [FormsController.submitFormJobAsync] Starting polling for job: ' +
                jobResult.jobId
            );
            pollUntilComplete(
                apiService,
                jobResult.jobId,
                formProcessId,
                processService
            );
            System.debug(
                '### [FormsController.submitFormJobAsync] Polling complete'
            );
        } catch (Exception e) {
            System.debug(
                '### [FormsController.submitFormJobAsync] EXCEPTION: ' +
                e.getMessage()
            );
            System.debug(
                '### [FormsController.submitFormJobAsync] Stack trace: ' +
                e.getStackTraceString()
            );

            // Mark error on Form Process
            FormsProcessService processService = new FormsProcessService();
            processService.markError(
                formProcessId,
                'Async job failed: ' + e.getMessage()
            );
        }

        System.debug('### [FormsController.submitFormJobAsync] END');
    }

    /**
     * @description Get Form Process status by ID
     * Used for polling from LWC
     * @param formProcessId Form_Process__c ID
     * @return Form_Process__c record
     */
    @AuraEnabled(cacheable=false)
    public static Form_Process__c getFormProcessStatus(Id formProcessId) {
        try {
            return [
                SELECT Id, Status__c, Form_URL__c, Error_Message__c
                FROM Form_Process__c
                WHERE Id = :formProcessId
                LIMIT 1
            ];
        } catch (Exception e) {
            throw new AuraHandledException(
                'Failed to get form process status: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Get Form Processes for an operation
     * @param operationId Operation__c ID
     * @return List<Form_Process__c> Form processes
     */
    @AuraEnabled(cacheable=true)
    public static List<Form_Process__c> getFormProcesses(Id operationId) {
        try {
            FormsProcessService processService = new FormsProcessService();
            return processService.getFormProcesses(operationId);
        } catch (Exception e) {
            throw new AuraHandledException(
                'Failed to get form processes: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Get all Form Processes for operations related to a contact
     * @param contactId Contact ID (Insured Person)
     * @return List<Form_Process__c> Form processes
     */
    @AuraEnabled(cacheable=false)
    public static List<Form_Process__c> getFormProcessesForContact(
        Id contactId
    ) {
        try {
            return [
                SELECT
                    Id,
                    Name,
                    Status__c,
                    Form_URL__c,
                    Error_Message__c,
                    CreatedDate,
                    Operation__c,
                    Operation__r.Name,
                    toLabel(Operation__r.Operation_Type__c),
                    Operation__r.Life_Policy__r.Policy_Number__c,
                    toLabel(Operation__r.Life_Policy__r.RecordType.Name)
                FROM Form_Process__c
                WHERE Operation__r.Insured_Person__c = :contactId
                ORDER BY CreatedDate DESC
                LIMIT 100
            ];
        } catch (Exception e) {
            throw new AuraHandledException(
                'Failed to get form processes for contact: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Poll 2Team API until job completes or times out
     * @param apiService FormsApiService instance
     * @param jobId Job ID from API
     * @param formProcessId Form_Process__c ID
     * @param processService FormsProcessService instance
     * @return String Form URL when complete
     */
    private static String pollUntilComplete(
        FormsApiService apiService,
        String jobId,
        Id formProcessId,
        FormsProcessService processService
    ) {
        System.debug(
            '### [FormsController.pollUntilComplete] START - jobId: ' + jobId
        );
        Integer maxAttempts = 30; // 30 attempts with 2 second intervals = 1 minute max
        Integer attemptCount = 0;

        while (attemptCount < maxAttempts) {
            attemptCount++;
            System.debug(
                '### [FormsController.pollUntilComplete] Poll attempt ' +
                    attemptCount +
                    '/' +
                    maxAttempts
            );

            FormsApiService.FormPollResult pollResult = apiService.pollFormJob(
                jobId
            );
            System.debug(
                '### [FormsController.pollUntilComplete] Poll result - done: ' +
                    pollResult.done +
                    ', isError: ' +
                    pollResult.isError
            );

            if (pollResult.isError) {
                System.debug(
                    '### [FormsController.pollUntilComplete] ERROR: ' +
                    pollResult.errorMessage
                );
                processService.markError(
                    formProcessId,
                    pollResult.errorMessage
                );
                throw new FormsException(
                    'Polling error: ' + pollResult.errorMessage
                );
            }

            if (pollResult.done) {
                // Success - update Form Process with URL
                System.debug(
                    '### [FormsController.pollUntilComplete] SUCCESS! Form URL: ' +
                    pollResult.formUrl
                );
                processService.markCompleted(formProcessId, pollResult.formUrl);
                return pollResult.formUrl;
            }

            System.debug(
                '### [FormsController.pollUntilComplete] Not done yet, continuing...'
            );
            // Not done yet, wait before next poll
            // Note: In Apex, we can't actually sleep synchronously in a web context
            // This will poll immediately. For production, consider using Platform Events
            // or Queueable with delayed execution
        }

        // Timeout
        System.debug(
            '### [FormsController.pollUntilComplete] TIMEOUT after ' +
                maxAttempts +
                ' attempts'
        );
        processService.markError(
            formProcessId,
            'Form generation timed out after ' + maxAttempts + ' attempts'
        );
        throw new FormsException(
            'Form generation timed out. Please try again.'
        );
    }

    /**
     * @description Delete an operation
     * @param operationId Operation__c ID to delete
     */
    @AuraEnabled
    public static void deleteFormOperation(Id operationId) {
        try {
            if (operationId == null) {
                throw new AuraHandledException('Operation ID is required');
            }

            List<Operation__c> operationsToDelete = [
                SELECT Id
                FROM Operation__c
                WHERE Id = :operationId
                WITH SECURITY_ENFORCED
                LIMIT 1
            ];

            if (operationsToDelete.isEmpty()) {
                throw new AuraHandledException('Operation not found');
            }

            delete operationsToDelete;
        } catch (DmlException e) {
            throw new AuraHandledException(
                'Error deleting operation: ' + e.getMessage()
            );
        } catch (Exception e) {
            throw new AuraHandledException(
                'Unexpected error: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Delete a form process
     * @param formProcessId Form_Process__c ID to delete
     */
    @AuraEnabled
    public static void deleteFormProcess(Id formProcessId) {
        try {
            if (formProcessId == null) {
                throw new AuraHandledException('Form Process ID is required');
            }

            List<Form_Process__c> formProcessesToDelete = [
                SELECT Id
                FROM Form_Process__c
                WHERE Id = :formProcessId
                WITH SECURITY_ENFORCED
                LIMIT 1
            ];

            if (formProcessesToDelete.isEmpty()) {
                throw new AuraHandledException('Form Process not found');
            }

            delete formProcessesToDelete;
        } catch (DmlException e) {
            throw new AuraHandledException(
                'Error deleting form process: ' + e.getMessage()
            );
        } catch (Exception e) {
            throw new AuraHandledException(
                'Unexpected error: ' + e.getMessage()
            );
        }
    }
}