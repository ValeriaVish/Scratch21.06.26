public with sharing class PdfFlatUploaderController {
    @AuraEnabled
    public static void uploadFlattenedPdf(
        String recordId,
        String fileName,
        String base64Data
    ) {
        Blob fileBody = EncodingUtil.base64Decode(base64Data);

        ContentVersion cv = new ContentVersion();
        cv.Title = fileName.endsWith('.pdf')
            ? fileName.removeEnd('.pdf')
            : fileName;
        cv.PathOnClient = fileName.endsWith('.pdf')
            ? fileName
            : fileName + '.pdf';
        cv.VersionData = fileBody;
        cv.ReasonForChange = 'FLATTENED_PDF';
        insert cv;

        Id contentDocumentId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ]
        .ContentDocumentId;

        ContentDocumentLink link = new ContentDocumentLink();
        link.ContentDocumentId = contentDocumentId;
        link.LinkedEntityId = recordId;
        link.ShareType = 'V';
        link.Visibility = 'AllUsers';
        insert link;
    }
}