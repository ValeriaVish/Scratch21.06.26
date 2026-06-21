public with sharing class ContentDocumentLinkTriggerHandler extends TriggerHandler {
    @TestVisible
    private static Boolean byPassTrigger = false;

    private IDML dml { get; private set; }

    public ContentDocumentLinkTriggerHandler() {
        this(DMLFactory.getInstance());
    }

    public ContentDocumentLinkTriggerHandler(DMLFactory dmlFactory) {
        this.dml = dmlFactory.dml;
    }

    public override void afterInsert(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        if (byPassTrigger) {
            return;
        }

        List<ContentDocumentLink> cdls = (List<ContentDocumentLink>) newRecordList;
        map<Id, List<ContentDocumentLink>> validCdlsMap = new Map<Id, List<ContentDocumentLink>>();

        // Track Input_From_External_System__c records that received files
        Set<Id> inputSystemIds = new Set<Id>();

        for (ContentDocumentLink cdl : cdls) {
            if (
                cdl.LinkedEntityId.getSObjectType() == Contact.getSObjectType()
            ) {
                if (!validCdlsMap.containskey(cdl.LinkedEntityId)) {
                    validCdlsMap.put(
                        cdl.LinkedEntityId,
                        new List<ContentDocumentLink>()
                    );
                }
                validCdlsMap.get(cdl.LinkedEntityId).add(cdl);
            } else if (
                cdl.LinkedEntityId.getSObjectType() ==
                Schema.getGlobalDescribe()
                    .get('ProFin__Input_From_External_System__c')
            ) {
                // Track Input_From_External_System__c records
                inputSystemIds.add(cdl.LinkedEntityId);
            }
        }

        // Publish platform events for Input_From_External_System__c file uploads
        if (!inputSystemIds.isEmpty()) {
            publishPlatformEventsForInputs(inputSystemIds);
        }

        if (validCdlsMap.size() > 0) {
            Map<Id, Contact> contactsMap = new Map<Id, Contact>(
                SelectorFactory.getInstance()
                    .getContactSelector(Contact.getSObjectType())
                    .selectById(
                        validCdlsMap.keySet(),
                        new List<Schema.SObjectField>{
                            Contact.Id,
                            Contact.Household__c,
                            Contact.RecordTypeId
                        }
                    )
            );

            String clientContactRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();

            List<ContentDocumentLink> newCdlsToUpdate = new List<ContentDocumentLink>();
            for (Id contactId : validCdlsMap.keySet()) {
                List<ContentDocumentLink> cdlsForEachContact = validCdlsMap.get(
                    contactId
                );
                for (ContentDocumentLink cdl : cdlsForEachContact) {
                    if (
                        contactsMap.get(contactId).RecordTypeId ==
                        clientContactRecordTypeId
                    ) {
                        if (contactsMap.get(contactId).Household__c != null) {
                            Id householdId = contactsMap.get(contactId)
                                .Household__c;
                            ContentDocumentLink newCdl = new ContentDocumentLink();
                            newCdl.LinkedEntityId = householdId;
                            newCdl.ContentDocumentId = cdl.ContentDocumentId;
                            newCdl.Visibility = cdl.Visibility;
                            newCdl.ShareType = cdl.ShareType;

                            newCdlsToUpdate.add(newCdl);
                        }
                    }
                }
            }
            if (newCdlsToUpdate.size() > 0) {
                List<Database.SaveResult> result = this.dml.doInsert(
                    (List<SObject>) newCdlsToUpdate
                );

                byPassTrigger = true;
            }
        }
    }

    // Helper method to publish platform events for Input_From_External_System__c
    private void publishPlatformEventsForInputs(Set<Id> inputSystemIds) {
        // Query Input_From_External_System__c to get related Contact/Finance_Consult__c and Carrier
        List<SObject> inputs = Database.query(
            'SELECT Id, ProFin__Insured_Person__c, ProFin__Potential__c, ProFin__Carrier__c ' +
                'FROM ProFin__Input_From_External_System__c ' +
                'WHERE Id IN :inputSystemIds ' +
                'AND ProFin__Direction__c = \'Inbound\' ' +
                'AND ProFin__Carrier__c != null'
        );

        // Track unique record IDs to avoid duplicate events
        Map<String, Insurance_Files_Received__e> eventsToPublish = new Map<String, Insurance_Files_Received__e>();

        // Collect IDs to find related records
        Set<Id> contactIds = new Set<Id>();
        Set<Id> financeConsultIds = new Set<Id>();

        for (SObject input : inputs) {
            String contactId = (String) input.get('ProFin__Insured_Person__c');
            String financeConsultId = (String) input.get(
                'ProFin__Potential__c'
            );
            String carrierId = (String) input.get('ProFin__Carrier__c');

            // Publish event for Contact if present
            if (contactId != null && !eventsToPublish.containsKey(contactId)) {
                Insurance_Files_Received__e contactEvent = new Insurance_Files_Received__e();
                contactEvent.Record_Id__c = contactId;
                contactEvent.Carrier_Id__c = carrierId;
                eventsToPublish.put(contactId, contactEvent);
                contactIds.add(contactId);
            }

            // Publish event for Finance_Consult if present
            if (
                financeConsultId != null &&
                !eventsToPublish.containsKey(financeConsultId)
            ) {
                Insurance_Files_Received__e fcEvent = new Insurance_Files_Received__e();
                fcEvent.Record_Id__c = financeConsultId;
                fcEvent.Carrier_Id__c = carrierId;
                eventsToPublish.put(financeConsultId, fcEvent);
                financeConsultIds.add(financeConsultId);
            }
        }

        // Query related Finance_Consult records for the Contacts and publish events for them too
        if (!contactIds.isEmpty()) {
            List<SObject> financeConsults = Database.query(
                'SELECT Id, ProFin__Insured_Person__c ' +
                    'FROM ProFin__Finance_Consult__c ' +
                    'WHERE ProFin__Insured_Person__c IN :contactIds'
            );

            for (SObject fc : financeConsults) {
                String fcId = (String) fc.get('Id');
                if (!eventsToPublish.containsKey(fcId)) {
                    // Get the carrier from the original input
                    String carrierId;
                    for (SObject input : inputs) {
                        if (
                            input.get('ProFin__Insured_Person__c') ==
                            fc.get('ProFin__Insured_Person__c')
                        ) {
                            carrierId = (String) input.get(
                                'ProFin__Carrier__c'
                            );
                            break;
                        }
                    }

                    Insurance_Files_Received__e fcEvent = new Insurance_Files_Received__e();
                    fcEvent.Record_Id__c = fcId;
                    fcEvent.Carrier_Id__c = carrierId;
                    eventsToPublish.put(fcId, fcEvent);
                }
            }
        }

        // Query related Contact records for the Finance_Consults and publish events for them too
        if (!financeConsultIds.isEmpty()) {
            List<SObject> financeConsultsWithContact = Database.query(
                'SELECT Id, ProFin__Insured_Person__c ' +
                    'FROM ProFin__Finance_Consult__c ' +
                    'WHERE Id IN :financeConsultIds ' +
                    'AND ProFin__Insured_Person__c != null'
            );

            for (SObject fc : financeConsultsWithContact) {
                String contactId = (String) fc.get('ProFin__Insured_Person__c');
                if (
                    contactId != null && !eventsToPublish.containsKey(contactId)
                ) {
                    // Get the carrier from the original input
                    String carrierId;
                    for (SObject input : inputs) {
                        if (input.get('ProFin__Potential__c') == fc.get('Id')) {
                            carrierId = (String) input.get(
                                'ProFin__Carrier__c'
                            );
                            break;
                        }
                    }

                    Insurance_Files_Received__e contactEvent = new Insurance_Files_Received__e();
                    contactEvent.Record_Id__c = contactId;
                    contactEvent.Carrier_Id__c = carrierId;
                    eventsToPublish.put(contactId, contactEvent);
                }
            }
        }

        // Publish all events
        if (!eventsToPublish.isEmpty()) {
            EventBus.publish(eventsToPublish.values());
        }
    }
}