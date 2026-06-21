public with sharing class MislakaFilesController {
    @InvocableMethod(label='Send File to External API')
    public static void sendFileToApi(List<Request> requests) {
        for (Request reqData : requests) {
            for (String contentDocumentId : reqData.contentDocumentIDs) {
                uploadFileAsync(
                    contentDocumentId,
                    reqData.linkedEntityId,
                    reqData.recordId,
                    reqData.isContact
                );
            }
        }
    }

    public static void uploadFileAsync(
        String contentDocumentId,
        String linkedEntityId,
        Id recordId,
        Boolean isContact
    ) {
        ContentVersion contentVersion = [
            SELECT Id, VersionData, Title, ContentDocumentId
            FROM ContentVersion
            WHERE ContentDocumentId = :contentDocumentId
            WITH USER_MODE
            LIMIT 1
        ];

        String fileName = contentVersion.Title;
        ContentDocumentLink existingLink;
        list<ContentDocumentLink> existingLinks = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE
                ContentDocumentId = :contentVersion.ContentDocumentId
                AND LinkedEntityId = :linkedEntityId
            WITH USER_MODE
            LIMIT 1
        ];
        if (!existingLinks.isEmpty()) {
            existingLink = existingLinks[0];
        }

        if (existingLink == null) {
            // If the link doesn't exist, create it
            ContentDocumentLink cdl = new ContentDocumentLink(
                ContentDocumentId = contentVersion.ContentDocumentId,
                LinkedEntityId = linkedEntityId
            );
            if (!Test.isRunningTest()) {
                insert as user cdl;
            } else {
                insert cdl;
            }
        }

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

        ContentDistribution cd = [
            SELECT Id, ContentDownloadUrl
            FROM ContentDistribution
            WHERE Id = :cds.Id
            WITH USER_MODE
            LIMIT 1
        ];

        Id logRecordTypeId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
            .get('Mislaka')
            .getRecordTypeId();

        Load_Identifier__c log = new Load_Identifier__c();
        log.Name = fileName;
        log.File_Name__c = fileName;
        if (!String.isBlank(linkedEntityId)) {
            log.OwnerId = linkedEntityId;
            log.Selected_Owner__c = linkedEntityId;
        }
        if (!String.isBlank(recordId)) {
            System.Debug('isContact: ' + isContact);
            if (isContact) {
                log.Insured_Person__c = recordId;
            } else {
                log.Potential__c = recordId;
            }
        }
        log.Load_Status__c = 'Waiting For Data';
        log.RecordTypeId = logRecordTypeId;
        log.Mode__c = 'Manual';
        log.Event_Type__c = '9100';
        insert log;

        List<Global_URL__mdt> urls = [
            SELECT Id, Label, url__c, url_id__c
            FROM Global_URL__mdt
            WHERE url_id__c = 'mislaka'
            LIMIT 1
        ];

        if (urls.isEmpty()) {
            return;
        }

        Global_URL__mdt url = urls[0];

        if (url.url__c == null || String.isBlank(url.url__c)) {
            return;
        }

        sendData(cd.ContentDownloadUrl, fileName, log.Id, url.url__c);
    }

    @future(callout=true)
    public static void sendData(
        String contentDownloadUrl,
        String fileName,
        Id recordId,
        String callbackUrl
    ) {
        Map<String, Object> payload = new Map<String, Object>();
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:ProFin__upload_files_s3/upload');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(60000);
        payload.put('logId', recordId);
        payload.put('file_link', contentDownloadUrl);
        payload.put('callbackUrl', callbackUrl + '/upload_mislaka_file');
        String jsonBody = JSON.serialize(payload);
        req.setBody(jsonBody);
        Http http = new Http();
        try {
            HttpResponse res = http.send(req);
            if (res.getStatusCode() != 200) {
                updateLogStatus(
                    recordId,
                    'Failed',
                    'File upload failed. Status: ' +
                        res.getStatusCode() +
                        ' Response: ' +
                        res.getBody()
                );
            }
        } catch (System.CalloutException e) {
            updateLogStatus(
                recordId,
                'Failed',
                'Callout failed: ' + e.getMessage()
            );
        }
    }

    private static void updateLogStatus(
        Id recordId,
        String status,
        String errorMessage
    ) {
        System.debug(
            LoggingLevel.ERROR,
            'MislakaFilesController.sendData error: ' + errorMessage
        );
        try {
            Load_Identifier__c log = new Load_Identifier__c(
                Id = recordId,
                Load_Status__c = status
            );
            update log;
        } catch (Exception ex) {
            System.debug(
                LoggingLevel.ERROR,
                'Failed to update log status: ' + ex.getMessage()
            );
        }
    }

    public class Request {
        @InvocableVariable(label='Content Document IDs')
        public List<String> contentDocumentIDs;

        @InvocableVariable(label='Linked Entity ID')
        public String linkedEntityId;

        @InvocableVariable(label='Releted Record ID')
        public String recordId;

        @InvocableVariable(label='Is Contact')
        public Boolean isContact;
    }
}