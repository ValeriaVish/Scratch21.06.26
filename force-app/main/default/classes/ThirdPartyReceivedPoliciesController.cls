public with sharing class ThirdPartyReceivedPoliciesController {
    @AuraEnabled(cacheable=true)
    public static List<CarrierWrapper> getCarriersWithFiles(Id recordId) {
        try {
            if (recordId == null) {
                throwAuraException('Record ID is required');
            }

            // Resolve all record IDs for this person (Contact + related Finance_Consult__c)
            PersonRecordIds personIds = resolvePersonRecordIds(recordId);
            String whereClause = buildWhereClause(personIds);

            // Single dynamic query for all person's records
            Set<Id> contactIds = personIds.contactIds;
            Set<Id> financeConsultIds = personIds.financeConsultIds;
            String query =
                'SELECT Id, Name, Carrier__c, Carrier__r.Name, Carrier__r.Logo_Static_Resource_Name__c, Direction__c, RecordType.DeveloperName ' +
                'FROM Input_From_External_System__c ' +
                'WHERE ' +
                whereClause +
                ' AND RecordType.DeveloperName = \'Insurance_Companies\' ' +
                'AND Direction__c = \'Inbound\' ' +
                'AND Carrier__c != null ' +
                'ORDER BY Carrier__r.Name';

            List<Input_From_External_System__c> inputs = Database.query(query);

            if (inputs.isEmpty()) {
                return new List<CarrierWrapper>();
            }

            // Collect all Input IDs to query files
            Set<Id> inputIds = new Set<Id>();
            for (Input_From_External_System__c input : inputs) {
                inputIds.add(input.Id);
            }

            // Query files attached to these records
            List<ContentDocumentLink> links = [
                SELECT
                    Id,
                    LinkedEntityId,
                    ContentDocument.Id,
                    ContentDocument.Title,
                    ContentDocument.FileExtension,
                    ContentDocument.FileType,
                    ContentDocument.CreatedDate,
                    ContentDocument.ContentSize
                FROM ContentDocumentLink
                WHERE LinkedEntityId IN :inputIds
                ORDER BY ContentDocument.CreatedDate DESC
            ];

            // Map: Input ID -> List of Files
            Map<Id, List<ContentDocumentLink>> filesByInput = new Map<Id, List<ContentDocumentLink>>();
            for (ContentDocumentLink link : links) {
                if (!filesByInput.containsKey(link.LinkedEntityId)) {
                    filesByInput.put(
                        link.LinkedEntityId,
                        new List<ContentDocumentLink>()
                    );
                }
                filesByInput.get(link.LinkedEntityId).add(link);
            }

            // Group by Carrier
            Map<Id, CarrierWrapper> carrierMap = new Map<Id, CarrierWrapper>();

            for (Input_From_External_System__c input : inputs) {
                // Only include carriers that have files
                if (
                    !filesByInput.containsKey(input.Id) ||
                    input.Carrier__c == null
                ) {
                    continue;
                }

                // Create or get carrier wrapper
                CarrierWrapper wrapper;
                if (!carrierMap.containsKey(input.Carrier__c)) {
                    wrapper = new CarrierWrapper();
                    wrapper.carrierId = input.Carrier__c;
                    wrapper.carrierName = input.Carrier__r.Name;
                    wrapper.logoResourceName = input.Carrier__r.Logo_Static_Resource_Name__c;
                    wrapper.files = new List<FileWrapper>();
                    carrierMap.put(input.Carrier__c, wrapper);
                } else {
                    wrapper = carrierMap.get(input.Carrier__c);
                }

                // Add files from this input to the carrier
                for (ContentDocumentLink link : filesByInput.get(input.Id)) {
                    FileWrapper fileWrapper = new FileWrapper();
                    fileWrapper.contentDocumentId = link.ContentDocument.Id;
                    fileWrapper.title = link.ContentDocument.Title;
                    fileWrapper.fileExtension = link.ContentDocument.FileExtension;
                    fileWrapper.createdDate = link.ContentDocument.CreatedDate;
                    fileWrapper.fileSize = link.ContentDocument.ContentSize;
                    wrapper.files.add(fileWrapper);
                }
            }

            // Convert map to list and return
            List<CarrierWrapper> result = carrierMap.values();

            // Sort by carrier name
            result.sort();

            return result;
        } catch (AuraHandledException e) {
            // Re-throw AuraHandledException as-is (validation errors)
            throw e;
        } catch (Exception e) {
            // Wrap unexpected exceptions with context
            throw new AuraHandledException(
                'Error fetching policy documents: ' + e.getMessage()
            );
        }
    }

    // Resolves Contact and Finance_Consult__c IDs for a person
    private static PersonRecordIds resolvePersonRecordIds(Id recordId) {
        PersonRecordIds result = new PersonRecordIds();
        String objectType = recordId.getSObjectType()
            .getDescribe()
            .getLocalName();

        if (objectType == 'Contact') {
            result.contactIds.add(recordId);
            for (Finance_Consult__c fc : [
                SELECT Id
                FROM Finance_Consult__c
                WHERE Insured_Person__c = :recordId
            ]) {
                result.financeConsultIds.add(fc.Id);
            }
        } else if (objectType == 'Finance_Consult__c') {
            Finance_Consult__c fc = [
                SELECT Id, Insured_Person__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
                LIMIT 1
            ];

            if (fc.Insured_Person__c != null) {
                result.contactIds.add(fc.Insured_Person__c);
                for (Finance_Consult__c siblingFc : [
                    SELECT Id
                    FROM Finance_Consult__c
                    WHERE Insured_Person__c = :fc.Insured_Person__c
                ]) {
                    result.financeConsultIds.add(siblingFc.Id);
                }
            } else {
                result.financeConsultIds.add(recordId);
            }
        } else {
            throwAuraException('Unsupported object type: ' + objectType);
        }

        return result;
    }

    // Builds WHERE clause for querying files from both Contact and Finance_Consult__c
    private static String buildWhereClause(PersonRecordIds personIds) {
        Boolean hasContact = !personIds.contactIds.isEmpty();
        Boolean hasFinanceConsults = !personIds.financeConsultIds.isEmpty();

        if (hasContact && hasFinanceConsults) {
            return '(Insured_Person__c IN :contactIds OR Potential__c IN :financeConsultIds)';
        } else if (hasContact) {
            return 'Insured_Person__c IN :contactIds';
        } else {
            return 'Potential__c IN :financeConsultIds';
        }
    }

    // Holds resolved Contact and Finance_Consult__c IDs
    private class PersonRecordIds {
        public Set<Id> contactIds = new Set<Id>();
        public Set<Id> financeConsultIds = new Set<Id>();
    }

    // Wrapper class for carrier data
    public class CarrierWrapper implements Comparable {
        @AuraEnabled
        public Id carrierId { get; set; }

        @AuraEnabled
        public String carrierName { get; set; }

        @AuraEnabled
        public String logoResourceName { get; set; }

        @AuraEnabled
        public List<FileWrapper> files { get; set; }

        // Implement Comparable to sort by carrier name
        public Integer compareTo(Object compareTo) {
            CarrierWrapper compareToCarrier = (CarrierWrapper) compareTo;
            if (carrierName == compareToCarrier.carrierName)
                return 0;
            if (carrierName > compareToCarrier.carrierName)
                return 1;
            return -1;
        }
    }

    // Wrapper class for file data
    public class FileWrapper {
        @AuraEnabled
        public Id contentDocumentId { get; set; }

        @AuraEnabled
        public String title { get; set; }

        @AuraEnabled
        public String fileExtension { get; set; }

        @AuraEnabled
        public Datetime createdDate { get; set; }

        @AuraEnabled
        public Integer fileSize { get; set; }
    }

    // Helper method to throw AuraHandledException with proper message
    private static void throwAuraException(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message);
        throw e;
    }
}