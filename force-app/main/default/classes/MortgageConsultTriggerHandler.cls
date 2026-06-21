public with sharing class MortgageConsultTriggerHandler extends TriggerHandler {
    @TestVisible
    private static Boolean byPassTrigger = false;

    private static IMortgageConsultEventHelper mortgageConsultEventHelper = new MortgageConsultEventHelper();
    private IDML dml;

    public MortgageConsultTriggerHandler() {
        this(DMLFactory.getInstance());
    }
    public MortgageConsultTriggerHandler(DMLFactory factory) {
        this.dml = factory.dml;
    }

    public override void afterInsert(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        if (byPassTrigger) {
            return;
        }

        mortgageConsultEventHelper
            .handleEvents(
                (List<Mortgage_Consult__c>) newRecordMap.values(),
                this.dml
            );
    }

    public override void afterUpdate(
        Map<Id, SObject> newRecordMap,
        Map<Id, SObject> oldRecordMap
    ) {
        if (byPassTrigger) {
            return;
        }

        List<Mortgage_Consult__c> changedStatusMortgageConsults = new List<Mortgage_Consult__c>();
        for (
            Mortgage_Consult__c mortgageConsult : (List<Mortgage_Consult__c>) newRecordMap.values()
        ) {
            if (
                mortgageConsult.Status__c !=
                ((Mortgage_Consult__c) oldRecordMap.get(mortgageConsult.Id))
                    .Status__c
            ) {
                changedStatusMortgageConsults.add(mortgageConsult);
            }
        }

        if (changedStatusMortgageConsults.size() > 0) {
            mortgageConsultEventHelper
                .handleEvents(changedStatusMortgageConsults, this.dml);
        }
    }

    @TestVisible
    private static void setMortgageConsultEventHelperWithMocks(
        IMortgageConsultEventHelper mortgageConsultEventHelperWithMocks
    ) {
        mortgageConsultEventHelper = mortgageConsultEventHelperWithMocks;
    }
}