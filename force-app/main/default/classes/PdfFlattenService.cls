public class PdfFlattenService {
    public static Blob flattenPdf(Blob pdfContent, String fileName) {
        // Step 1 — send the raw PDF to Lambda; receive an S3 presigned URL.
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:PdfUpload_API');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/pdf');
        req.setBodyAsBlob(pdfContent);
        req.setTimeout(120000);

        HttpResponse res = new Http().send(req);
        if (res.getStatusCode() != 200) {
            throw new PdfFlattenException(
                'PDF flatten failed (' +
                    res.getStatusCode() +
                    '): ' +
                    res.getBody()
            );
        }

        Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(
            res.getBody()
        );
        String presignedUrl = (String) payload.get('url');

        // Step 2 — download the rasterised PDF from S3.
        HttpRequest s3Req = new HttpRequest();
        s3Req.setEndpoint(presignedUrl);
        s3Req.setMethod('GET');
        s3Req.setTimeout(120000);

        HttpResponse s3Res = new Http().send(s3Req);
        if (s3Res.getStatusCode() != 200) {
            throw new PdfFlattenException(
                'S3 download failed (' + s3Res.getStatusCode() + ')'
            );
        }

        return s3Res.getBodyAsBlob();
    }

    public class PdfFlattenException extends Exception {
    }
}