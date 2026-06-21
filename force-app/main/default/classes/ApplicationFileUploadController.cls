public with sharing class ApplicationFileUploadController {
    @InvocableMethod(label='Send File to External API')
    public static void sendFileToApi(List<Request> requests) {
        for (Request reqData : requests) {
            for (String contentDocumentId : reqData.contentDocumentIDs) {
                // Call the future method to handle the file upload asynchronously
                System.Debug(contentDocumentId);
                uploadFileAsync(
                    contentDocumentId,
                    reqData.linkedEntityId,
                    reqData.recordId
                );
            }
        }
    }

    public static void uploadFileAsync(
        String contentDocumentId,
        String linkedEntityId,
        Id recordId
    ) {
        ContentVersion contentVersion = [
            SELECT Id, VersionData, Title, ContentDocumentId
            FROM ContentVersion
            WHERE ContentDocumentId = :contentDocumentId
            WITH USER_MODE
            LIMIT 1
        ];

        String fileName = contentVersion.Title;

        // Check if the ContentDocumentLink already exists
        ContentDocumentLink existingLink = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE
                ContentDocumentId = :contentVersion.ContentDocumentId
                AND LinkedEntityId = :linkedEntityId
            WITH USER_MODE
            LIMIT 1
        ];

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
        ContentDistribution cd = [
            SELECT Id, ContentDownloadUrl
            FROM ContentDistribution
            WHERE Id = :cds.Id
            WITH USER_MODE
            LIMIT 1
        ];
        sendData(cd.ContentDownloadUrl, fileName, recordId);
    }

    @future(callout=true)
    public static void sendData(
        String contentDownloadUrl,
        String fileName,
        Id recordId
    ) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(
            'https://hook.eu1.make.com/e9lqe485osras76vs3xld2xkxp4cziwb'
        ); // Replace with your external API endpoint
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        String jsonBody =
            '{"name":"' +
            fileName +
            '", "link":"' +
            contentDownloadUrl +
            '", "recordId":"' +
            recordId +
            '"}';
        req.setBody(jsonBody);
        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            throw new CalloutException(
                'File upload failed. Status: ' +
                    res.getStatusCode() +
                    ' Response: ' +
                    res.getBody()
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
    }
}