public with sharing class FileUploadHarBituh {
    @InvocableMethod(label='Send File to External API')
    public static void sendFileToApi(List<Request> requests) {
        for (Request reqData : requests) {
            for (String contentDocumentId : reqData.contentDocumentIDs) {
                // Call the future method to handle the file upload asynchronously
                uploadFileAsync(
                    contentDocumentId,
                    reqData.recordId,
                    reqData.userRecordId
                );
            }
        }
    }

    public static void uploadFileAsync(
        String contentDocumentId,
        String recordId,
        String userRecordId
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
        try {
            List<Finance_Consult__c> finances = [
                SELECT Id
                FROM Finance_Consult__c
                WHERE Id = :recordId
            ];

            List<Contact> contacts = [
                SELECT Id
                FROM Contact
                WHERE Id = :recordId
            ];

            ContentVersion contentVersion;

            List<ContentVersion> contentVersions = [
                SELECT VersionData, Title, ContentDocumentId
                FROM ContentVersion
                WHERE ContentDocumentId = :contentDocumentId
                WITH USER_MODE
                LIMIT 1
            ];

            if (!contentVersions.isEmpty()) {
                contentVersion = contentVersions[0];
            }

            if (contentVersion == null) {
                return;
            }

            String fileName = contentVersion.Title;

            // Check if the ContentDocumentLink already exists
            List<ContentDocumentLink> existingLink = [
                SELECT Id, LinkedEntityId, ContentDocumentId
                FROM ContentDocumentLink
                WHERE
                    ContentDocumentId = :contentVersion.ContentDocumentId
                    AND LinkedEntityId = :userRecordId
                WITH USER_MODE
                LIMIT 1
            ];

            if (existingLink.isEmpty()) {
                // If the link doesn't exist, create it
                ContentDocumentLink cdl = new ContentDocumentLink(
                    ContentDocumentId = contentVersion.ContentDocumentId,
                    LinkedEntityId = userRecordId
                );
                if (!Test.isRunningTest()) {
                    insert as user cdl;
                } else {
                    insert cdl;
                }
            }

            Account carrier = ProdukziaWrapper.getCarrierId(fileName);

            Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habituch')
                .getRecordTypeId();

            Load_Identifier__c log = new Load_Identifier__c();
            log.RecordTypeId = logRecordTypeId;
            log.Name = fileName;
            log.File_Name__c = fileName;
            log.OwnerId = userRecordId;
            log.Load_Status__c = 'Waiting For Data';
            log.Mode__c = 'Manual';

            if (carrier != null) {
                log.Carrier__c = carrier.Id;
            }
            if (!finances.isEmpty()) {
                log.Potential__c = recordId;
            }
            if (!contacts.isEmpty()) {
                log.Insured_Person__c = recordId;
            }
            insert log;

            ContentDocumentLink newRecordLink = new ContentDocumentLink(
                ContentDocumentId = contentVersion.ContentDocumentId,
                LinkedEntityId = log.Id,
                ShareType = 'I' // Internal sharing (adjust as needed)
            );

            // Generate public link
            ContentDistribution cds = new ContentDistribution();
            // ContentDistribution.Name is capped at 100; "Public Link for " is 16,
            // so the title must fit in 84 to avoid STRING_TOO_LONG rolling back the upload.
            String titleForCd = contentVersion.Title;
            if (titleForCd != null && titleForCd.length() > 84) {
                titleForCd = titleForCd.substring(0, 84);
            }
            cds.Name = 'Public Link for ' + titleForCd;
            cds.ContentVersionId = contentVersion.Id;
            if (!Test.isRunningTest()) {
                insert as user cds;
            } else {
                insert cds;
            }

            // Query the ContentDistribution record again
            ContentDistribution cd;

            List<ContentDistribution> cdis = [
                SELECT Id, ContentDownloadUrl
                FROM ContentDistribution
                WHERE Id = :cds.Id
                WITH USER_MODE
                LIMIT 1
            ];

            if (!cdis.isEmpty()) {
                cd = cdis[0];
            }

            if (cd != null) {
                sendData(cd.ContentDownloadUrl, fileName, recordId, log.Id);
            }

            return;
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בטעינת קובץ הר הביטוח - ' + e.getMessage(),
                recordId,
                null,
                null
            );
        }
    }

    @future(callout=true)
    public static void sendData(
        String contentDownloadUrl,
        String fileName,
        String recordId,
        String logId
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
        HttpRequest req = new HttpRequest();
        req.setEndpoint(
            'callout:ProFin__Har_Habituch_API_Getaway/upload_hb_file'
        );
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        String jsonBody =
            '{"name":"' +
            fileName +
            '", "link":"' +
            contentDownloadUrl +
            '", "record_id":"' +
            recordId +
            '", "log_id":"' +
            logId +
            '"}';

        req.setBody(jsonBody);
        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            pub.publishNotification(
                'שגיאה בטעינת ' +
                    fileName +
                    ' למחולל\nהשגיאה :' +
                    res.getBody(),
                logId,
                null,
                null
            );
            throw new CalloutException(
                'File upload failed. Status: ' +
                    res.getStatusCode() +
                    ' Response: ' +
                    res.getBody()
            );
        }

        pub.publishNotification(
            'המערכת טענה את ' + fileName + 'בהצלחה',
            logId,
            null,
            null
        );
    }

    public class Request {
        @InvocableVariable(label='Content Document IDs')
        public List<String> contentDocumentIDs;

        @InvocableVariable(label='Record ID')
        public String recordId;

        @InvocableVariable(label='User Record ID')
        public String userRecordId;
    }
}