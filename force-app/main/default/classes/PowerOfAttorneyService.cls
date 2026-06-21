public with sharing class PowerOfAttorneyService {
    @InvocableMethod(
        label='Power Of Attorney'
        description='Send Power Of Attorney Templates'
    )
    public static void sendPowerOfAttorneyTemplates(List<Request> requests) {
        if (requests.size() > 0) {
            NotificationPublisher pub = new NotificationPublisher(
                'Power_Of_Attorney'
            );

            Request request = requests[0];

            String recordId = request.recordId;
            SObject record;
            List<String> nispahList = new List<String>();

            List<Finance_Consult__c> finance = [
                SELECT
                    Id,
                    Name,
                    First_Name__c,
                    Last_Name__c,
                    Mobile_Phone__c,
                    Email__c,
                    Sell_Rep__c,
                    National_ID_VAT_Number__c,
                    Insured_Person__c,
                    Owner.Id,
                    Mailing_City__c,
                    Mailing_Street__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
                LIMIT 1
            ];

            List<Contact> contact = [
                SELECT
                    Id,
                    Name,
                    FirstName,
                    LastName,
                    Mobile__c,
                    MobilePhone,
                    Email,
                    Sell_Rep__c,
                    MailingAddress,
                    National_ID__c,
                    Source_Lead_Of_Contact__c,
                    Owner.Id,
                    MailingCity,
                    MailingStreet
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ];

            List<Elementary_Policy__c> elementaryPolicies = new List<Elementary_Policy__c>();

            List<Life_Policy__c> lifePolicies = new List<Life_Policy__c>();

            Payload payload = new Payload();

            if (!finance.isEmpty()) {
                payload.record = finance[0];
                if (request.nispahA != false)
                    nispahList.add('50363');
                if (request.nispahB != false)
                    nispahList.add('50364');
                if (request.nispahC != false)
                    nispahList.add('50365');
            }

            if (!contact.isEmpty()) {
                payload.record = contact[0];
                if (request.nispahA != false)
                    nispahList.add('50366');
                if (request.nispahB != false)
                    nispahList.add('50367');
                if (request.nispahC != false)
                    nispahList.add('50369');
            }

            payload.selectedTemplates = nispahList;
            if (payload.familyMembers == null) {
                payload.familyMembers = new List<Family_Member__c>();
            } else {
                payload.familyMembers = request.familyMembers;
            }
            payload.whatsapp = request.whatsapp;
            payload.sms = request.sms;
            payload.email = request.email;
            payload.agencyId = request.agencyId;
            payload.userId = request.userId;
            payload.linkOnly = request.linkOnly;
            System.enqueueJob(new PowerOfAttorneyQueueable(payload));
        }
    }

    @future(callout=true)
    public static void easyDocWebhook(
        String requestLogId,
        String status,
        Boolean form
    ) {
        NotificationPublisher pub = new NotificationPublisher(
            'Power_Of_Attorney'
        );

        List<Request_Log__c> requestLogs = [
            SELECT
                Id,
                Name,
                Signing_Document_ID__c,
                Signing_Document_Status__c,
                Insured_Person__c,
                Potential_Policy__c,
                Expiration_Date__c,
                Expiration_Status__c,
                Power_Of_Attorney_Type__c,
                OwnerId
            FROM Request_Log__c
            WHERE Id = :requestLogId AND Signing_Document_Status__c != 'Signed'
            LIMIT 1
        ];
        if (!requestLogs.isEmpty()) {
            Request_Log__c requestLog = requestLogs[0];
            if (status == 'Signed') {
                requestLog.Signature_date__c = Date.today();
                requestLog.Expiration_Date__c = setExpireDate(
                    requestLog.Power_Of_Attorney_Type__c
                );
                requestLog.Expiration_Status__c = 'Active';
                requestLog.Signing_Document_Status__c = status;
                update requestLog;

                String notificationTitle;
                if (String.isNotBlank(requestLog.Insured_Person__c)) {
                    List<Contact> records = [
                        SELECT Id, Name
                        FROM Contact
                        WHERE Id = :requestLog.Insured_Person__c
                        LIMIT 1
                    ];
                    if (!records.isEmpty()) {
                        Contact record = records[0];
                        notificationTitle =
                            'מסמך ייפוי כוח חתום נכנס למערכת עבור ' +
                            record.Name;
                        pub.publishNotification(
                            notificationTitle,
                            requestLogId,
                            null,
                            requestLog.OwnerId
                        );
                    }
                }

                if (String.isNotBlank(requestLog.Potential_Policy__c)) {
                    List<Finance_Consult__c> records = [
                        SELECT Id, Name
                        FROM Finance_Consult__c
                        WHERE Id = :requestLog.Potential_Policy__c
                        LIMIT 1
                    ];
                    if (!records.isEmpty()) {
                        Finance_Consult__c record = records[0];
                        notificationTitle =
                            'מסמך ייפוי כוח חתום נכנס למערכת עבור ' +
                            record.Name;
                        pub.publishNotification(
                            notificationTitle,
                            requestLogId,
                            null,
                            requestLog.OwnerId
                        );
                    }
                }

                if (form) {
                    System.enqueueJob(
                        new UploadDraftFormQueueable(
                            requestLog.Id,
                            requestLog.ProFin__Signing_Document_ID__c
                        )
                    );
                } else {
                }
            }
        }
    }

    public static Date setExpireDate(String value) {
        Date today = Date.today();
        Date expireDate;

        switch on value {
            when '2' {
                expireDate = today.addMonths(1);
            }
            when '3' {
                expireDate = today.addMonths(3);
            }
            when '4' {
                expireDate = today.addDays(5);
            }
            when else {
                expireDate = null; // default: today
            }
        }
        return expireDate;
    }

    @TestVisible
    public class Request {
        @InvocableVariable(label='Record Id')
        public String recordId;
        @InvocableVariable(label='Whatsapp')
        public Boolean whatsapp;
        @InvocableVariable(label='Sms')
        public Boolean sms;
        @InvocableVariable(label='Email')
        public Boolean email;
        @InvocableVariable(label='Family Members')
        public List<Family_Member__c> familyMembers;
        @InvocableVariable(label='User ID')
        public String userId;
        @InvocableVariable(label='Nispah A')
        public Boolean nispahA;
        @InvocableVariable(label='Nispah B')
        public Boolean nispahB;
        @InvocableVariable(label='Nispah C')
        public Boolean nispahC;
        @InvocableVariable(label='Agency Id')
        public String agencyId;
        @InvocableVariable(label='Link Only')
        public Boolean linkOnly;
    }

    @TestVisible
    public class Payload {
        @TestVisible
        public SObject record;
        @TestVisible
        public Id agencyId;
        @TestVisible
        public Boolean email;
        @TestVisible
        public Boolean whatsapp;
        @TestVisible
        public Boolean sms;
        @TestVisible
        public String userId;
        @TestVisible
        public Boolean linkOnly;
        @TestVisible
        public List<String> selectedTemplates;
        @TestVisible
        public List<ProFin__Family_Member__c> familyMembers = new List<ProFin__Family_Member__c>();
    }

    @TestVisible
    private class UploadDraftFormQueueable implements Queueable, Database.AllowsCallouts {
        private String requestLogId;
        private String formId;

        public UploadDraftFormQueueable(String requestLogId, String formId) {
            this.requestLogId = requestLogId;
            this.formId = formId;
        }

        public void execute(QueueableContext context) {
            EasyDoc ed = new EasyDoc();
            String base64FileContent;
            base64FileContent = ed.getFormFile(formId);
            if (base64FileContent == null) {
                System.debug('Error retrieving draft form.');
                return;
            }

            Blob fileContent = EncodingUtil.base64Decode(base64FileContent);

            String fileName;
            fileName = 'SignedForm_' + formId + '.pdf';

            uploadFileToRecord(requestLogId, fileContent, fileName);
        }
    }

    @TestVisible
    private static void uploadFileToRecord(
        Id recordId,
        Blob fileContent,
        String fileName
    ) {
        ContentVersion cv = new ContentVersion();
        cv.Title = fileName;
        cv.PathOnClient = fileName;
        cv.VersionData = fileContent;
        cv.IsMajorVersion = true;
        insert cv;

        ContentVersion insertedCv = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];

        // Step 2: Create a ContentDocumentLink to associate the file with the record
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = insertedCv.ContentDocumentId; // Link to the file
        cdl.LinkedEntityId = recordId; // The record to associate the file with
        cdl.ShareType = 'V'; // Viewer permission for the file
        cdl.Visibility = 'AllUsers'; // Set visibility to all users
        insert cdl; // Insert ContentDocumentLink to associate the file with the record
    }
}