public class EmailWithAttachments {
    @InvocableMethod(
        label='Send Email with Attachments'
        description='Send email to contact with related documents'
    )
    public static void sendEmail(List<EmailRequest> requests) {
        if (requests.isEmpty()) {
            return;
        }

        EmailRequest req = requests[0];
        Contact contactRecord;
        Finance_Consult__c financeRecord;
        List<Request_Log__c> requestLogs = new List<Request_Log__c>();
        List<ContentDocumentLink> docLinks = new List<ContentDocumentLink>();
        List<Messaging.EmailFileAttachment> attachments = new List<Messaging.EmailFileAttachment>();
        String emailAddress;

        List<Contact> contactRecords = [
            SELECT Id, Name, Email
            FROM Contact
            WHERE Id = :req.recordId
            LIMIT 1
        ];

        // Query related request logs
        List<Finance_Consult__c> financeRecords = [
            SELECT Id, Name, Email__c
            FROM Finance_Consult__c
            WHERE Id = :req.recordId
            LIMIT 1
        ];

        requestLogs = [
            SELECT
                Id,
                Name,
                Request_Log__c,
                Insured_Person__c,
                Potential_Policy__c,
                ProFin__Document_ID__c
            FROM Request_Log__c
            WHERE Request_Log__c = :req.envelopRecordId
        ];

        if (requestLogs.isEmpty()) {
            return;
        }

        if (financeRecords.isEmpty() && contactRecords.isEmpty()) {
            return;
        } else {
            if (!financeRecords.isEmpty()) {
                financeRecord = financeRecords[0];
                emailAddress = financeRecord.Email__c;
            }

            if (!contactRecords.isEmpty()) {
                contactRecord = contactRecords[0];
                emailAddress = contactRecord.Email;
            }
        }

        if (emailAddress == null) {
            return;
        }

        for (Request_Log__c log : requestLogs) {
            // Collect related documents
            List<ContentDocumentLink> docs = [
                SELECT ContentDocumentId, LinkedEntityId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :log.Id
                LIMIT 1
            ];

            if (!docs.isEmpty()) {
                ContentDocumentLink doc = docs[0];
                docLinks.add(doc);
            }
        }

        System.Debug(docLinks);

        if (docLinks.isEmpty()) {
            return;
        }

        // Collect the ContentDocumentId values from the docLinks
        Set<Id> contentDocumentIds = new Set<Id>();

        for (ContentDocumentLink docLink : docLinks) {
            contentDocumentIds.add(docLink.ContentDocumentId);
        }

        System.Debug(contentDocumentIds);

        // Query the ContentDocuments based on the collected ContentDocumentIds
        List<ContentDocument> documents = [
            SELECT Id, Title
            FROM ContentDocument
            WHERE Id IN :contentDocumentIds
        ];

        if (documents.isEmpty()) {
            return;
        }

        // Prepare the email attachments using ContentVersion data
        for (ContentDocument doc : documents) {
            ContentVersion version = [
                SELECT VersionData, Title
                FROM ContentVersion
                WHERE ContentDocumentId = :doc.Id
                LIMIT 1
            ];

            Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
            attachment.setFileName(version.Title);
            attachment.setBody(version.VersionData);
            attachments.add(attachment);
        }

        // Prepare and send the email
        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new List<String>{ emailAddress });
        email.setSubject('מסמכי ייפוי כוח עבור מידעים חתומים');
        email.setPlainTextBody(
            'הי מצורף לכאן מסמכי ייפוי הכוח החתומים שלך לצפייה'
        );
        email.setFileAttachments(attachments);

        try {
            System.Debug(email);
            if (!Test.isRunningTest()) {
                MessagingService.sendEmail(email);
            }
        } catch (Exception e) {
            System.debug('Exception while sending email: ' + e.getMessage());
        }
    }

    public class EmailRequest {
        @InvocableVariable(required=true)
        public Id recordId;

        @InvocableVariable(required=true)
        public String envelopRecordId;
    }
}