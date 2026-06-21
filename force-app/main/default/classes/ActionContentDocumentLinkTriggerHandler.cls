public class ActionContentDocumentLinkTriggerHandler {
    public void run() {
        System.debug('=== Trigger Execution Started ===');

        List<ContentDocumentLink> contentLinks = (List<ContentDocumentLink>) Trigger.new;
        List<ContentDocumentLink> newLinks = new List<ContentDocumentLink>();

        Set<Id> actionRecordIds = new Set<Id>();
        Map<Id, Id> actionToInsuredPersonMap = new Map<Id, Id>();

        // Step 1: Identify ContentDocumentLink related to ProFin__Action__c
        for (ContentDocumentLink cdl : contentLinks) {
            System.debug('Processing ContentDocumentLink: ' + cdl);
            try {
                Schema.SObjectType objType = cdl.LinkedEntityId.getSObjectType();
                if (objType == ProFin__Action__c.SObjectType) {
                    actionRecordIds.add(cdl.LinkedEntityId);
                    System.debug(
                        'Added to actionRecordIds: ' + cdl.LinkedEntityId
                    );
                }
            } catch (Exception e) {
                System.debug('Error checking object type: ' + e.getMessage());
            }
        }

        // Step 2: Fetch related ProFin__Insured_Person__c
        if (!actionRecordIds.isEmpty()) {
            for (ProFin__Action__c action : [
                SELECT Id, ProFin__Insured_Person__c
                FROM ProFin__Action__c
                WHERE Id IN :actionRecordIds
            ]) {
                if (action.ProFin__Insured_Person__c != null) {
                    actionToInsuredPersonMap.put(
                        action.Id,
                        action.ProFin__Insured_Person__c
                    );
                    System.debug(
                        'Mapping Action ID: ' +
                            action.Id +
                            ' to Insured Person ID: ' +
                            action.ProFin__Insured_Person__c
                    );
                } else {
                    System.debug(
                        'No Insured Person found for Action: ' + action.Id
                    );
                }
            }
        }

        // Step 3: Create new ContentDocumentLink for ProFin__Insured_Person__c
        for (ContentDocumentLink cdl : contentLinks) {
            if (actionToInsuredPersonMap.containsKey(cdl.LinkedEntityId)) {
                Id insuredPersonId = actionToInsuredPersonMap.get(
                    cdl.LinkedEntityId
                );
                ContentDocumentLink newLink = new ContentDocumentLink(
                    ContentDocumentId = cdl.ContentDocumentId,
                    LinkedEntityId = insuredPersonId,
                    ShareType = 'V',
                    Visibility = 'AllUsers'
                );
                newLinks.add(newLink);
                System.debug('Created new ContentDocumentLink: ' + newLink);
            }
        }

        // Step 4: Insert new links
        if (!newLinks.isEmpty()) {
            try {
                insert newLinks;
                System.debug('Inserted new ContentDocumentLinks successfully');
            } catch (Exception e) {
                System.debug(
                    'Error inserting new ContentDocumentLinks: ' +
                    e.getMessage()
                );
            }
        } else {
            System.debug('No new ContentDocumentLinks to insert');
        }

        System.debug('=== Trigger Execution Completed ===');
    }
}