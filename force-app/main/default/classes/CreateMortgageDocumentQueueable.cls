public with sharing class CreateMortgageDocumentQueueable implements Queueable, Database.AllowsCallouts {
    private NotificationPublisher publisher;
    private string webhookUrl = Mortgage_Document_Callout__c.getOrgDefaults()
        .EndPoint__c;
    private IMortgageConsultSelector selector;
    private IMortgageBorrowerSelector borrowerSelector;
    private IMortgageBankAccountSelector bankAccountSelector;
    private IMortgageObligationSelector obligationSelector;
    private IMortgageEmploymentSelector employmentSelector;
    private string mortgageRecordId;

    public CreateMortgageDocumentQueueable(
        string mortgageRecordId,
        NotificationPublisher publisher,
        IMortgageConsultSelector selector,
        IMortgageBorrowerSelector borrowerSelector,
        IMortgageBankAccountSelector bankAccountSelector,
        IMortgageObligationSelector obligationSelector,
        IMortgageEmploymentSelector employmentSelector
    ) {
        this.mortgageRecordId = mortgageRecordId;
        this.publisher = publisher;
        this.selector = selector;
        this.borrowerSelector = borrowerSelector;
        this.bankAccountSelector = bankAccountSelector;
        this.obligationSelector = obligationSelector;
        this.employmentSelector = employmentSelector;
    }

    public void execute(System.QueueableContext context) {
        try {
            Mortgage_Consult__c mortgageConsultRecord = this.selector.getRecordById(
                    new Set<string>{ this.mortgageRecordId }
                )
                .get(0);
            if (mortgageConsultRecord != null) {
                MortgageDocumentRequestBuilder requestBody = new MortgageDocumentRequestBuilder(
                        mortgageConsultRecord
                    )
                    .populateBorrowers(
                        borrowerSelector.getBorrowersByConsultId(
                            mortgageRecordId
                        )
                    )
                    .populateEmployments(
                        employmentSelector.getEmploymentsByConsultId(
                            mortgageRecordId
                        )
                    )
                    .populateExistingObligations(
                        obligationSelector.getObligationsByConsultId(
                            mortgageRecordId
                        )
                    )
                    .populateBankAccounts(
                        bankAccountSelector.getBankAccountsByConsultId(
                            mortgageRecordId
                        )
                    );
                CreateGoogleDocumentPayload payload = requestBody.getPayload();
                System.debug(JSON.serializePretty(payload));

                HttpRequest request = new HttpRequest();
                request.setMethod('POST');
                request.setHeader('Content-Type', 'application/json');
                request.setBody(JSON.serialize(payload));
                request.setEndpoint(webhookUrl);
                HttpResponse response = new Http().send(request);

                publisher.publishNotification(
                    'Document Generated Successfully',
                    mortgageRecordId,
                    null,
                    null
                );
            }
        } catch (Exception e) {
            System.debug(e.getMessage() + ' @ ' + e.getStackTraceString());
            publisher.publishNotification(
                e.getMessage() + ' @ ' + e.getStackTraceString(),
                mortgageRecordId,
                null,
                null
            );
        }
    }
}