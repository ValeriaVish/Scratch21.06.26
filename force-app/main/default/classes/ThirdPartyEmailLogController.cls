public with sharing class ThirdPartyEmailLogController {
    @AuraEnabled(cacheable=true)
    public static List<EmailLogEntry> getEmailLog(
        Id recordId,
        Id loadIdentifierId
    ) {
        try {
            if (recordId == null) {
                throwAuraException('Record ID is required');
            }

            PersonRecordIds personIds = resolvePersonRecordIds(recordId);
            String whereClause = buildWhereClause(personIds);

            Set<Id> contactIds = personIds.contactIds;
            Set<Id> financeConsultIds = personIds.financeConsultIds;

            String loadFilter = loadIdentifierId != null
                ? ' AND Load_Identifier_Lookup__c = \'' +
                  loadIdentifierId +
                  '\''
                : '';

            String query =
                'SELECT Id, Direction__c, Carrier__c, Carrier__r.Name, ' +
                'Carrier__r.Logo_Static_Resource_Name__c, Carrier_Email__c, ' +
                'Load_Identifier_Lookup__c, Load_Identifier_Lookup__r.Name, ' +
                'CreatedDate, ' +
                '(SELECT Subject, Description, CreatedDate FROM Tasks ' +
                '  WHERE TaskSubtype = \'Email\' ORDER BY CreatedDate DESC LIMIT 1), ' +
                '(SELECT ContentDocumentId FROM ContentDocumentLinks LIMIT 1) ' +
                'FROM Input_From_External_System__c ' +
                'WHERE ' +
                whereClause +
                ' AND RecordType.DeveloperName = \'Insurance_Companies\' ' +
                'AND Carrier__c != null' +
                loadFilter +
                ' ORDER BY CreatedDate ASC';

            List<Input_From_External_System__c> inputs = Database.query(query);

            List<EmailLogEntry> result = new List<EmailLogEntry>();
            for (Input_From_External_System__c input : inputs) {
                EmailLogEntry entry = new EmailLogEntry();
                entry.inputId = input.Id;
                entry.direction = input.Direction__c;
                entry.carrierName = input.Carrier__r != null
                    ? input.Carrier__r.Name
                    : null;
                entry.carrierLogoResource = input.Carrier__r != null
                    ? input.Carrier__r.Logo_Static_Resource_Name__c
                    : null;
                entry.loadName = input.Load_Identifier_Lookup__r != null
                    ? input.Load_Identifier_Lookup__r.Name
                    : null;
                entry.hasAttachment =
                    input.ContentDocumentLinks != null &&
                    !input.ContentDocumentLinks.isEmpty();
                if (entry.hasAttachment) {
                    entry.contentDocumentId = input.ContentDocumentLinks[0]
                        .ContentDocumentId;
                }
                entry.carrierId = input.Carrier__c;
                entry.loadId = input.Load_Identifier_Lookup__c;

                if (input.Tasks != null && !input.Tasks.isEmpty()) {
                    Task t = input.Tasks[0];
                    entry.subject = t.Subject;
                    entry.emailDateTime = t.CreatedDate;
                    entry.rawDescription = t.Description;
                    entry.senderEmail = extractSender(t.Description);
                    entry.receiverEmail = extractReceiver(t.Description);
                    entry.body = extractBody(t.Description);
                } else {
                    entry.emailDateTime = input.CreatedDate;
                }

                result.add(entry);
            }

            return result;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(
                'Error fetching email log: ' + e.getMessage()
            );
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<LoadOption> getLoadOptions(Id recordId) {
        try {
            if (recordId == null) {
                throwAuraException('Record ID is required');
            }

            PersonRecordIds personIds = resolvePersonRecordIds(recordId);

            Set<Id> contactIds = personIds.contactIds;
            Set<Id> financeConsultIds = personIds.financeConsultIds;
            String whereClause = buildWhereClause(personIds);

            String query =
                'SELECT Id, Name, Load_Status__c, CreatedDate ' +
                'FROM Load_Identifier__c ' +
                'WHERE ' +
                whereClause +
                ' AND RecordType.DeveloperName = \'Insurance_Companies\' ' +
                'ORDER BY CreatedDate DESC';

            List<Load_Identifier__c> loads = Database.query(query);

            List<LoadOption> options = new List<LoadOption>();
            for (Load_Identifier__c load : loads) {
                LoadOption option = new LoadOption();
                option.loadId = load.Id;
                option.status = load.Load_Status__c;
                String dateStr = load.CreatedDate != null
                    ? load.CreatedDate.format('dd/MM/yyyy')
                    : '';
                option.label =
                    dateStr +
                    (load.Load_Status__c != null
                        ? ' | ' + load.Load_Status__c
                        : '');
                options.add(option);
            }

            return options;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(
                'Error fetching load options: ' + e.getMessage()
            );
        }
    }

    // Parses "Sender: <email>" from Task Description
    private static String extractSender(String description) {
        if (String.isBlank(description)) {
            return null;
        }
        for (String line : description.split('\n')) {
            if (line.startsWithIgnoreCase('Sender:')) {
                return line.substringAfter('Sender:').trim();
            }
        }
        return null;
    }

    // Parses "Receiver: <email>" from Task Description
    private static String extractReceiver(String description) {
        if (String.isBlank(description)) {
            return null;
        }
        for (String line : description.split('\n')) {
            if (line.startsWithIgnoreCase('Receiver:')) {
                return line.substringAfter('Receiver:').trim();
            }
        }
        return null;
    }

    // Returns body text after the Sender/Receiver header block
    private static String extractBody(String description) {
        if (String.isBlank(description)) {
            return null;
        }
        Integer firstBlankLine = description.indexOf('\n\n');
        if (firstBlankLine == -1) {
            return description;
        }
        return description.substring(firstBlankLine + 2).trim();
    }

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

    private static void throwAuraException(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message);
        throw e;
    }

    private class PersonRecordIds {
        public Set<Id> contactIds = new Set<Id>();
        public Set<Id> financeConsultIds = new Set<Id>();
    }

    public class EmailLogEntry {
        @AuraEnabled
        public Id inputId { get; set; }

        @AuraEnabled
        public String direction { get; set; }

        @AuraEnabled
        public String carrierName { get; set; }

        @AuraEnabled
        public String carrierLogoResource { get; set; }

        @AuraEnabled
        public String subject { get; set; }

        @AuraEnabled
        public String senderEmail { get; set; }

        @AuraEnabled
        public String receiverEmail { get; set; }

        @AuraEnabled
        public String body { get; set; }

        @AuraEnabled
        public String rawDescription { get; set; }

        @AuraEnabled
        public Datetime emailDateTime { get; set; }

        @AuraEnabled
        public Boolean hasAttachment { get; set; }

        @AuraEnabled
        public Id contentDocumentId { get; set; }

        @AuraEnabled
        public Id carrierId { get; set; }

        @AuraEnabled
        public Id loadId { get; set; }

        @AuraEnabled
        public String loadName { get; set; }
    }

    public class LoadOption {
        @AuraEnabled
        public Id loadId { get; set; }

        @AuraEnabled
        public String label { get; set; }

        @AuraEnabled
        public String status { get; set; }
    }
}