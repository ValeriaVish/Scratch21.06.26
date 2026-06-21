public class LackOfClaimsPollerQueueable implements Queueable, Database.AllowsCallouts {

    private static final String POLL_PATH = '/check_car_insurance';
    private static final Integer MAX_ATTEMPTS = 10;
    private static final Integer POLL_DELAY_MINUTES = 2;

    private Id offerId;
    private Integer attempt;

    // carNumber removed from Queueable state — Salesforce validates non-SF-ID
    // String values in enqueueJob when called from within a Queueable context.
    // File name is now derived from the API response's fileName field instead.
    public LackOfClaimsPollerQueueable(Id offerId, Integer attempt) {
        this.offerId = offerId;
        this.attempt = attempt;
    }

    // Backward-compatible constructor — carNumber intentionally ignored
    public LackOfClaimsPollerQueueable(Id offerId, String carNumber, Integer attempt) {
        this.offerId = offerId;
        this.attempt = attempt;
    }

    public void execute(QueueableContext ctx) {
        if (attempt >= MAX_ATTEMPTS) {
            System.debug(LoggingLevel.WARN,
                'LackOfClaimsPoller: max attempts (' + MAX_ATTEMPTS + ') reached for offerId=' + offerId);
            return;
        }

        Blob pdfBlob = null;
        String apiFileName = null;

        try {
            Get_Car_Insurance_Settings__c settings = Get_Car_Insurance_Settings__c.getOrgDefaults();

            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:Get_Car_Insurance_API' + POLL_PATH + '?offerId=' + offerId);
            req.setMethod('GET');
            req.setHeader('Content-Type', 'application/json');
            if (String.isNotBlank(settings?.API_Key__c)) {
                req.setHeader('X-API-Key', settings.API_Key__c);
            }
            if (String.isNotBlank(settings?.Basic_Auth_Header__c)) {
                req.setHeader('Authorization', 'Basic ' + settings.Basic_Auth_Header__c);
            }
            req.setTimeout(30000);

            HttpResponse res = new Http().send(req);

            // Read body once to avoid repeated heap allocation for large responses
            String responseBody = res.getBody();

            System.debug(LoggingLevel.DEBUG,
                'LackOfClaimsPoller: HTTP ' + res.getStatusCode()
                + ' Content-Type=' + res.getHeader('Content-Type')
                + ' bodyLen=' + responseBody?.length()
                + ' bodySnippet=' + responseBody?.abbreviate(200)
                + ' offerId=' + offerId + ' attempt=' + attempt);

            if (res.getStatusCode() < 200 || res.getStatusCode() >= 300) {
                System.debug(LoggingLevel.ERROR,
                    'LackOfClaimsPoller: HTTP ' + res.getStatusCode() + ' for offerId=' + offerId);
                requeue();
                return;
            }

            if (isPending(res.getStatusCode(), responseBody)) {
                System.debug(LoggingLevel.INFO,
                    'LackOfClaimsPoller: still pending for offerId=' + offerId + ' attempt=' + attempt);
                requeue();
                return;
            }

            pdfBlob = LackOfClaimsController.extractPdf(res);
            if (pdfBlob == null) {
                System.debug(LoggingLevel.WARN,
                    'LackOfClaimsPoller: extractPdf returned null for offerId=' + offerId
                    + ' attempt=' + attempt
                    + ' bodySnippet=' + responseBody?.abbreviate(300));
                requeue();
                return;
            }

            // Extract file name from the API response if available
            apiFileName = extractApiFileName(responseBody);

        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR,
                'LackOfClaimsPoller error for offerId=' + offerId + ': ' + e.getMessage() + ' | ' + e.getStackTraceString());
            requeue();
            return;
        }

        // PDF is ready — attach it. Outside the try-catch intentionally.
        String fileName = String.isNotBlank(apiFileName)
            ? 'העדר_תביעות_' + apiFileName
            : 'העדר_תביעות_' + offerId + '.pdf';
        LackOfClaimsController.attachFileToOffer(offerId, pdfBlob, fileName);
    }

    private Boolean isPending(Integer statusCode, String body) {
        if (statusCode == 202) return true;
        if (String.isBlank(body)) return false;
        try {
            Map<String, Object> j = (Map<String, Object>) JSON.deserializeUntyped(body);
            String status = String.valueOf(j.get('status') ?? '').toLowerCase();
            return status == 'pending' || status == 'processing';
        } catch (Exception e) {
            return false;
        }
    }

    private String extractApiFileName(String body) {
        if (String.isBlank(body)) return null;
        try {
            Map<String, Object> j = (Map<String, Object>) JSON.deserializeUntyped(body);
            return (String) j.get('fileName');
        } catch (Exception e) {
            return null;
        }
    }

    private void requeue() {
        try {
            System.AsyncOptions opts = new System.AsyncOptions();
            opts.minimumQueueableDelayInMinutes = POLL_DELAY_MINUTES;
            System.enqueueJob(
                new LackOfClaimsPollerQueueable(offerId, attempt + 1),
                opts
            );
        } catch (Exception e) {
            System.debug(LoggingLevel.WARN,
                'LackOfClaimsPoller: could not re-enqueue for offerId=' + offerId + ': ' + e.getMessage());
        }
    }
}