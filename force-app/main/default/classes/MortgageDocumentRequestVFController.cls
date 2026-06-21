public with sharing class MortgageDocumentRequestVFController {
    private ApexPages.StandardController standardController;
    private string recordId { get; set; }

    public MortgageDocumentRequestVFController(
        ApexPages.StandardController injectedController
    ) {
        standardController = injectedController;
        recordId = standardController.getId();
    }

    public PageReference initializeDocumentSendAction() {
        // enqueue job to send document to google doc
        NotificationPublisher pub = new NotificationPublisher(
            'Mortgage_Document_Integration_Update'
        );
        IMortgageConsultSelector selector = SelectorFactory.getInstance()
            .getMortgageConsultSelector();
        IMortgageBankAccountSelector bankAccountSelector = SelectorFactory.getInstance()
            .getMortgageBankAccountSelector();
        IMortgageBorrowerSelector borrowerSelector = SelectorFactory.getInstance()
            .getMortgageBorrowerSelector();
        IMortgageEmploymentSelector employmentSelector = SelectorFactory.getInstance()
            .getMortgageEmploymentSelector();
        IMortgageObligationSelector obligationSelector = SelectorFactory.getInstance()
            .getMortgageObligationSelector();
        System.enqueueJob(
            new CreateMortgageDocumentQueueable(
                recordId,
                pub,
                selector,
                borrowerSelector,
                bankAccountSelector,
                obligationSelector,
                employmentSelector
            )
        );
        return new PageReference('/' + recordId);
    }
}