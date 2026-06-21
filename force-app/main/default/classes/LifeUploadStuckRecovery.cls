/**
 * STOP-GAP: temporary scheduler for bmc-prod (and any other org affected
 * by the same routing bug) that catches Life Production LIDs stuck on
 * "Waiting For Data" and re-sends them to the Life Lambda
 * (/upload_produkzia_file) directly. The managed package's
 * FileUploadHandlerProdukzia.sendData currently routes Life uploads to
 * the legacy Mislaka watchdog instead of the Lambda, so without this
 * recovery they sit indefinitely.
 *
 * Remove this class and unschedule the job after the package version
 * containing the routing fix (commit bd5bc2a6) is installed.
 *
 * Schedule:
 *   System.schedule('Life upload recovery — :00', '0 0 * * * ?', new LifeUploadStuckRecovery());
 *   System.schedule('Life upload recovery — :15', '0 15 * * * ?', new LifeUploadStuckRecovery());
 *   System.schedule('Life upload recovery — :30', '0 30 * * * ?', new LifeUploadStuckRecovery());
 *   System.schedule('Life upload recovery — :45', '0 45 * * * ?', new LifeUploadStuckRecovery());
 */
public with sharing class LifeUploadStuckRecovery implements Schedulable {
    // Wait this long before treating a LID as stuck. The normal flow may
    // legitimately take a couple minutes between LID insert and the @future
    // callout completing — don't fight that. Non-final so tests can flip
    // it to a negative number (so freshly-inserted test data qualifies as
    // "stuck" for SOQL coverage).
    @TestVisible
    private static Integer stuckAfterMinutes = 5;

    // Cap per scheduled run so a flood of stuck rows doesn't blow Apex
    // governor limits on callouts (max 100 per Queueable transaction).
    @TestVisible
    private static Integer maxPerRun = 25;

    // Don't try to recover anything older than this — uploads from weeks
    // ago are usually intentionally Failed and their ContentDistribution
    // links may have expired or the file was deleted.
    @TestVisible
    private static Integer maxAgeDays = 7;

    public void execute(SchedulableContext sc) {
        // Schedulable can't do callouts directly — hand off to a Queueable.
        System.enqueueJob(new RecoverJob());
    }

    public class RecoverJob implements Queueable, Database.AllowsCallouts {
        public void execute(QueueableContext qc) {
            DateTime cutoffStuck = DateTime.now()
                .addMinutes(-stuckAfterMinutes);
            DateTime cutoffOld = DateTime.now().addDays(-maxAgeDays);
            Integer pageSize = maxPerRun;

            List<ProFin__Load_Identifier__c> stuck = [
                SELECT
                    Id,
                    Name,
                    ProFin__File_Name__c,
                    ProFin__Selected_Carrier__c,
                    ProFin__Selected_Carrier__r.ProFin__Vat_Number__c
                FROM ProFin__Load_Identifier__c
                WHERE
                    ProFin__Load_Status__c = 'Waiting For Data'
                    AND RecordType.DeveloperName = 'Prat'
                    AND CreatedDate < :cutoffStuck
                    AND CreatedDate > :cutoffOld
                ORDER BY CreatedDate ASC
                LIMIT :pageSize
            ];

            if (stuck.isEmpty())
                return;

            // Bulk-load the linked ContentDocument id per LID — the original
            // managed-package upload flow inserts one CDL when it creates
            // the LID, so this is normally present.
            Set<Id> lidIds = new Map<Id, ProFin__Load_Identifier__c>(stuck)
                .keySet();
            Map<Id, Id> lidToCv = new Map<Id, Id>();
            for (ContentDocumentLink cdl : [
                SELECT LinkedEntityId, ContentDocument.LatestPublishedVersionId
                FROM ContentDocumentLink
                WHERE LinkedEntityId IN :lidIds
            ]) {
                if (!lidToCv.containsKey(cdl.LinkedEntityId)) {
                    lidToCv.put(
                        cdl.LinkedEntityId,
                        cdl.ContentDocument.LatestPublishedVersionId
                    );
                }
            }

            // Bulk-load existing public ContentDistribution URLs for those
            // ContentVersions. The original flow inserted a CD too, so we
            // expect each one to have a public URL ready.
            Map<Id, String> cvToPublicUrl = new Map<Id, String>();
            if (!lidToCv.isEmpty()) {
                Set<Id> cvIds = new Set<Id>(lidToCv.values());
                for (ContentDistribution cd : [
                    SELECT ContentVersionId, ContentDownloadUrl
                    FROM ContentDistribution
                    WHERE ContentVersionId IN :cvIds
                    ORDER BY CreatedDate DESC
                ]) {
                    if (!cvToPublicUrl.containsKey(cd.ContentVersionId)) {
                        cvToPublicUrl.put(
                            cd.ContentVersionId,
                            cd.ContentDownloadUrl
                        );
                    }
                }
            }

            // Now hit the Lambda for each LID. No DML between any of these
            // callouts so we don't trip "uncommitted work pending."
            Integer sent = 0, skipped = 0;
            String sessionId = UserInfo.getSessionId();
            String instanceUrl = System.URL.getOrgDomainURL().toExternalForm();

            for (ProFin__Load_Identifier__c li : stuck) {
                Id cvId = lidToCv.get(li.Id);
                if (cvId == null) {
                    skipped++;
                    continue;
                }
                String publicUrl = cvToPublicUrl.get(cvId);
                if (String.isBlank(publicUrl)) {
                    skipped++;
                    continue;
                }

                String vat = li.ProFin__Selected_Carrier__c == null
                    ? ''
                    : (li.ProFin__Selected_Carrier__r.ProFin__Vat_Number__c ==
                          null
                          ? ''
                          : li.ProFin__Selected_Carrier__r.ProFin__Vat_Number__c);
                String fileName = String.isBlank(li.ProFin__File_Name__c)
                    ? li.Name
                    : li.ProFin__File_Name__c;

                Map<String, String> body = new Map<String, String>{
                    'name' => fileName,
                    'link' => publicUrl,
                    'file_type' => 'Produkzia-Life',
                    'log_id' => li.Id,
                    'selected_carrier_vat' => vat,
                    'session_id' => sessionId,
                    'instance_url' => instanceUrl
                };

                HttpRequest req = new HttpRequest();
                req.setEndpoint(
                    'callout:ProFin__Mislaka_API_Getaway/upload_produkzia_file'
                );
                req.setMethod('POST');
                req.setHeader('Content-Type', 'application/json');
                req.setBody(JSON.serialize(body));
                req.setTimeout(120000);

                try {
                    Http http = new Http();
                    HttpResponse res = http.send(req);
                    Integer code = res.getStatusCode();
                    System.debug('Recovery: LID=' + li.Id + ' → HTTP ' + code);
                    if (code >= 200 && code < 300) {
                        sent++;
                    } else {
                        skipped++;
                    }
                } catch (Exception e) {
                    skipped++;
                    System.debug(
                        'Recovery callout failed for ' +
                            li.Id +
                            ': ' +
                            e.getMessage()
                    );
                }
            }

            System.debug(
                'Life upload recovery: ' +
                    sent +
                    ' sent, ' +
                    skipped +
                    ' skipped, of ' +
                    stuck.size() +
                    ' stuck'
            );
        }
    }
}