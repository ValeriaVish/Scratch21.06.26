public with sharing class FileUploadHandlerProdukzia {
    @InvocableMethod(label='Send File to External API')
    public static void sendFileToApi(List<Request> requests) {
        for (Request reqData : requests) {
            for (String contentDocumentId : reqData.contentDocumentIDs) {
                // Call the future method to handle the file upload asynchronously
                uploadFileAsync(
                    contentDocumentId,
                    reqData.linkedEntityId,
                    reqData.filesType,
                    reqData.selectedOwnerId,
                    reqData.selectedProfitCenterId,
                    reqData.selectedSellRepId,
                    reqData.selectedCarrierVAT,
                    reqData.selectedCarrierName
                );
            }
        }
    }

    public static void uploadFileAsync(
        String contentDocumentId,
        String linkedEntityId,
        String filesType,
        String selectedOwnerId,
        String selectedProfitCenterId,
        String selectedSellRepId,
        String selectedCarrierVAT,
        String selectedCarrierName
    ) {
        List<ContentVersion> contentVersions = [
            SELECT Id, Title, ContentDocumentId
            FROM ContentVersion
            WHERE ContentDocumentId = :contentDocumentId
            WITH USER_MODE
            LIMIT 1
        ];
        if (contentVersions.isEmpty()) {
            return;
        }
        ContentVersion contentVersion = contentVersions[0];
        String fileName = contentVersion.Title;

        ContentDocumentLink existingLink;
        // Check if the ContentDocumentLink already exists
        List<ContentDocumentLink> existingLinks = [
            SELECT Id, ContentDocumentId, LinkedEntityId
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

        Id logRecordTypeId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
            .get('Prat')
            .getRecordTypeId();

        Account carrier = ProdukziaWrapper.getCarrierId(fileName);

        Account selectedCarrier;
        // Resolve the user's dropdown selection to a carrier Account. The LWC
        // sends a hardcoded VAT that can differ from the org Account's
        // Vat_Number__c (איילון 520030677 vs 513741017, מגדל 520004896 vs
        // 512237744), so an exact-VAT query alone leaves Selected_Carrier__c
        // null for those carriers. getCarrierId covers exact VAT, known VAT
        // aliases, and name matching; the verbatim dropdown label is the final
        // fallback for org Accounts created without a VAT.
        if (!String.isBlank(selectedCarrierVAT)) {
            selectedCarrier = ProdukziaWrapper.getCarrierId(selectedCarrierVAT);
        }
        if (selectedCarrier == null && !String.isBlank(selectedCarrierName)) {
            selectedCarrier = ProdukziaWrapper.getCarrierId(selectedCarrierName);
        }

        System.Debug('selectedOwnerId: ' + selectedOwnerId);
        System.Debug('selectedProfitCenterId: ' + selectedProfitCenterId);
        System.Debug('selectedSellRepId: ' + selectedSellRepId);
        System.Debug('selectedCarrierVAT: ' + selectedCarrierVAT);
        Load_Identifier__c log = new Load_Identifier__c();
        // Meaningful LID name: "פרודוקציה <branch> - <carrier>". The carrier
        // label is the verbatim dropdown text the user picked, plumbed from the
        // uploader LWC. Non-UI callers (Workbench/Postman) that omit it fall
        // back to the raw file title.
        String branchWord = (filesType == 'Produkzia-Elementary')
            ? 'אלמנטרי'
            : 'חיים';
        String composedName = String.isNotBlank(selectedCarrierName)
            ? 'פרודוקציה ' + branchWord + ' - ' + selectedCarrierName
            : fileName;
        log.Name = composedName.length() > 80
            ? composedName.left(77) + '...'
            : composedName;
        log.File_Name__c = fileName;
        if (!String.isBlank(linkedEntityId)) {
            log.OwnerId = linkedEntityId;
        }
        if (!String.isBlank(selectedOwnerId)) {
            log.Selected_Owner__c = selectedOwnerId;
        }
        if (!String.isBlank(selectedProfitCenterId)) {
            log.Selected_Profit_Center__c = selectedProfitCenterId;
        }
        if (!String.isBlank(selectedSellRepId)) {
            log.Selected_Sell_Rep__c = selectedSellRepId;
        }
        log.Load_Status__c = 'Waiting For Data';
        log.RecordTypeId = logRecordTypeId;
        log.Mode__c = 'Manual';
        if (carrier != null) {
            log.Carrier__c = carrier.Id;
        }
        if (selectedCarrier != null) {
            log.Selected_Carrier__c = selectedCarrier.Id;
        }
        insert log;

        ContentDocumentLink newRecordLink = new ContentDocumentLink(
            ContentDocumentId = contentVersion.ContentDocumentId,
            LinkedEntityId = log.Id,
            ShareType = 'I'
        );
        insert newRecordLink;

        // Generate public link
        ContentDistribution cds = new ContentDistribution();
        // ContentDistribution.Name is capped at 100; "Public Link for " is 16,
        // so the title must fit in 84 to avoid STRING_TOO_LONG rolling back the LID.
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
        System.Debug('before');
        if (!cdis.isEmpty()) {
            System.Debug('assagin ' + cdis);
            cd = cdis[0];
        }

        if (cd != null) {
            System.Debug('run ' + cd);
            System.enqueueJob(
                new SendDataJob(
                    cd.ContentDownloadUrl,
                    fileName,
                    filesType,
                    log.Id,
                    selectedCarrierVAT,
                    contentVersion.Id
                )
            );
        }
    }

    // Queueable instead of @future so we can chain enqueueJob for batch processing
    public class SendDataJob implements Queueable, Database.AllowsCallouts {
        private String contentDownloadUrl,
            fileName,
            filesType,
            logId,
            selectedCarrierVAT,
            contentVersionId;
        public SendDataJob(
            String url,
            String name,
            String type,
            String logId,
            String vat,
            String cvId
        ) {
            this.contentDownloadUrl = url;
            this.fileName = name;
            this.filesType = type;
            this.logId = logId;
            this.selectedCarrierVAT = vat;
            this.contentVersionId = cvId;
        }
        public void execute(QueueableContext ctx) {
            sendData(
                contentDownloadUrl,
                fileName,
                filesType,
                logId,
                selectedCarrierVAT,
                contentVersionId
            );
        }
    }

    public static void sendData(
        String contentDownloadUrl,
        String fileName,
        String filesType,
        String logId,
        String selectedCarrierVAT,
        String contentVersionId
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

        // Each upload hits the right Lambda endpoint:
        //   • Produkzia-Life       → /upload_produkzia_file
        //   • Produkzia-Elementary → /upload_elementary_file
        // (Reverts the wrong assumption from 905b1528 that routed Life through
        // the legacy Mislaka watchdog — Life uploads then sat on
        // "Waiting For Data" forever because the Lambda never saw them.)
        String endpointPath = (filesType == 'Produkzia-Elementary')
            ? '/upload_elementary_file'
            : '/upload_produkzia_file';

        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:ProFin__Mislaka_API_Getaway' + endpointPath);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        // 2 minutes — large nested-zip files (e.g. Harel/Migdal multi-period
        // exports) take longer to download + parse on the Lambda side.
        req.setTimeout(120000);

        Map<String, String> bodyMap = new Map<String, String>();
        bodyMap.put('name', fileName);
        bodyMap.put('link', contentDownloadUrl);
        bodyMap.put('file_type', filesType);
        bodyMap.put('log_id', logId);
        bodyMap.put('selected_carrier_vat', selectedCarrierVAT);

        // Pass the running session so the Produkzia-Life Lambda can push
        // Policy_Staging chunks straight back into this org via apexrest
        // (avoids Lambda's 6MB inline response limit on big files).
        bodyMap.put('session_id', UserInfo.getSessionId());
        bodyMap.put(
            'instance_url',
            System.URL.getOrgDomainURL().toExternalForm()
        );

        // Inline the file as base64 only for small Elementary files. Life
        // files always go via download link (Life Lambda fetches itself,
        // and Life MBT exports tend to be MB-scale and would blow heap).
        // For Elementary, larger files would
        // blow Apex async heap (12MB) once raw bytes + base64 string + the
        // JSON-serialized request body are all in memory simultaneously. For
        // larger files Lambda falls back to the  (signed ContentDist
        // URL, no auth) and downloads directly. Threshold ~1.5MB keeps the
        // base64 (~2MB) + serialized body well under the 6MB heap budget the
        // callout itself needs.
        ContentVersion cvMeta = [
            SELECT ContentSize
            FROM ContentVersion
            WHERE Id = :contentVersionId
            LIMIT 1
        ];
        if (
            filesType == 'Produkzia-Elementary' &&
            cvMeta.ContentSize != null &&
            cvMeta.ContentSize < 200000
        ) {
            ContentVersion cv = [
                SELECT VersionData
                FROM ContentVersion
                WHERE Id = :contentVersionId
                LIMIT 1
            ];
            bodyMap.put(
                'file_content',
                EncodingUtil.base64Encode(cv.VersionData)
            );
            cv = null;
        }

        req.setBody(JSON.serialize(bodyMap));
        bodyMap = null;
        Http http = new Http();
        HttpResponse res = http.send(req);

        // Accept any 2xx — the Produkzia-Life Lambda returns 202 for async
        // dispatch (LID is updated asynchronously when chunks finish), while
        // Elementary returns 200 with sf_request inline.
        Integer code = res.getStatusCode();
        if (code < 200 || code >= 300) {
            // Extract the Lambda's structured `detail` if it's JSON; otherwise
            // keep the raw body. Common 422 case: empty/malformed carrier
            // file → "לא נמצאו פוליסות בקובץ ה-ZIP".
            String detail = res.getBody();
            try {
                Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                if (parsed != null && parsed.containsKey('detail')) {
                    detail = String.valueOf(parsed.get('detail'));
                }
            } catch (Exception ignored) {
                /* keep raw body */
            }

            pub.publishNotification(
                'שגיאה בטעינת ' + fileName + ' למחולל\nהשגיאה :' + detail,
                logId,
                null,
                null
            );

            // 4xx is a "expected" carrier-side condition (empty ZIP, malformed
            // payload, wrong VAT, etc.) — flip the LID to a terminal Failed
            // state with the carrier reason in Status__c, then return without
            // throwing. This avoids spamming the admin with email alerts on
            // every Migdal empty-ZIP shipment while still surfacing the
            // failure to the user via the LID's Status__c column.
            //
            // 5xx (and any non-2xx that's not 4xx) is treated as a genuine
            // Lambda/infrastructure bug worth paging the admin — re-throw so
            // the unhandled-exception email fires as before.
            if (code >= 400 && code < 500) {
                try {
                    update new Load_Identifier__c(
                        Id = logId,
                        Load_Status__c = 'Failed',
                        Status__c = ('Lambda ' + code + ': ' + detail).left(255)
                    );
                } catch (Exception ignored) {
                    /* best-effort cleanup — never throw from the failure path */
                }
                return;
            }

            throw new CalloutException(
                'File upload failed. Status: ' +
                    res.getStatusCode() +
                    ' Response: ' +
                    res.getBody()
            );
        }

        // 202 Accepted (Life async path) — Lambda will push staging back via
        // the session_id we sent; nothing more for sendData to do here.
        if (code == 202) {
            return;
        }

        // Extract sf_request from response and process directly (no callout back to SF).
        // Heap-conscious: each unused intermediate is nulled before the next allocation
        // so the file's response (which can be megabytes for nested-zip exports) never
        // stays in heap alongside its derivatives.
        String responseBodyStr = res.getBody();
        res = null;
        Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(
            responseBodyStr
        );
        responseBodyStr = null;
        Object sfRequestObj = responseBody.get('sf_request');
        responseBody = null;
        if (sfRequestObj != null) {
            // Lambda already includes isElementary in the sf_request payload, so we
            // serialize as-is — adding our own would create a duplicate field that
            // ProdukziaWrapper.PoliciesRequest deserialization rejects.
            String sfRequestJson = JSON.serialize(sfRequestObj);
            sfRequestObj = null;
            processLocally(sfRequestJson);
        }

        pub.publishNotification(
            'המערכת טענה את ' + fileName + ' למחולל בהצלחה',
            logId,
            null,
            null
        );
    }

    private static void processLocally(String sfRequestJson) {
        Date snapshotDate = Date.today();
        String monthNum = String.valueOf(snapshotDate.month());
        if (monthNum.length() == 1) {
            monthNum = '0' + monthNum;
        }
        String monthString =
            monthNum +
            '/' +
            String.valueOf(snapshotDate.year()).substring(2);

        // Untyped deserialize keeps heap to one Map+List rather than the much
        // heavier PoliciesRequest typed tree (each PolicyPayload + nested wrapper
        // objects roughly doubles the per-policy footprint).
        Map<String, Object> root = (Map<String, Object>) JSON.deserializeUntyped(
            sfRequestJson
        );
        sfRequestJson = null;

        String payloadId = String.valueOf(Crypto.getRandomLong());
        String loadId = (String) root.get('loadIdentifierId');
        String carrierId = (String) root.get('carrierId');
        Account carrier = ProdukziaWrapper.getCarrierId(carrierId);
        // Some companies have two known VAT numbers (LWC dropdown vs SF Account).
        // Try the alternate VAT if the primary lookup returned null.
        if (carrier == null && String.isNotBlank(carrierId)) {
            Map<String, String> vatAliases = new Map<String, String>{
                '512237744' => '520004896',
                '520004896' => '512237744',
                '513741017' => '520030677',
                '520030677' => '513741017'
            };
            String aliasVat = vatAliases.get(carrierId);
            if (String.isNotBlank(aliasVat)) {
                carrier = ProdukziaWrapper.getCarrierId(aliasVat);
            }
        }
        List<Object> policies = (List<Object>) root.get('payloadData');
        root = null;

        // Chunked insert: pop from the END of the list (O(1) — avoids O(N) shift),
        // build a bounded list of staging rows, insert + clear, repeat. Heap stays
        // bounded at one chunk regardless of total policy count.
        Set<String> allStagingIds = new Set<String>();
        Integer chunkSize = 50;
        Integer maxFieldLen = 131072;

        while (!policies.isEmpty()) {
            Integer takeCount = Math.min(chunkSize, policies.size());
            List<Policy_Staging__c> chunk = new List<Policy_Staging__c>();
            for (Integer i = 0; i < takeCount; i++) {
                Object policy = policies[policies.size() - 1];
                policies.remove(policies.size() - 1);

                // History: a recursive removeNulls() helper used to live
                // here, but it was the primary CPU consumer for large
                // rich-kisuim files (e.g. Harel Elementary ~200 policies →
                // Apex CPU limit exceeded). The native
                // suppressApexObjectNulls=true flag on JSON.serialize
                // achieves the same payload shrink without the CPU cost.
                String policyJson = JSON.serialize(policy, true);
                policy = null;

                Policy_Staging__c stage = new Policy_Staging__c();
                stage.Payload_Id__c = payloadId;
                stage.Snapshot_Date__c = snapshotDate;
                stage.Snapshot_Month__c = monthString;
                stage.Status__c = 'Processing';
                stage.Source__c = 'Elementary';
                stage.Load_Identifier__c = loadId;
                if (policyJson.length() > maxFieldLen) {
                    System.debug(
                        LoggingLevel.ERROR,
                        '{ "event": "policy_json_split", "source": "FileUploadHandlerProdukzia", "load_identifier": "' +
                            loadId +
                            '", "len": ' +
                            policyJson.length() +
                            ', "max": ' +
                            maxFieldLen +
                            ' }'
                    );
                    stage.Policy_Json__c = policyJson.substring(0, maxFieldLen);
                    stage.Policy_Json_Overflow__c = policyJson.substring(
                        maxFieldLen
                    );
                    stage.Is_Json_Split__c = true;
                } else {
                    stage.Policy_Json__c = policyJson;
                }
                chunk.add(stage);
            }
            insert chunk;
            for (Policy_Staging__c s : chunk) {
                allStagingIds.add(String.valueOf(s.Id));
            }
            chunk.clear();
        }
        policies = null;

        Boolean isElementary = true;
        if (!Test.isRunningTest()) {
            System.enqueueJob(
                new BatchLauncher(
                    isElementary,
                    allStagingIds,
                    payloadId,
                    loadId,
                    carrier
                )
            );
        }
    }

    public class BatchLauncher implements Queueable {
        private Boolean isElementary;
        private Set<String> payloadsIds;
        private String payloadId;
        private String loadId;
        private Account carrier;

        public BatchLauncher(
            Boolean isElementary,
            Set<String> payloadsIds,
            String payloadId,
            String loadId,
            Account carrier
        ) {
            this.isElementary = isElementary;
            this.payloadsIds = payloadsIds;
            this.payloadId = payloadId;
            this.loadId = loadId;
            this.carrier = carrier;
        }

        public void execute(QueueableContext context) {
            PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
                true,
                isElementary,
                payloadsIds,
                payloadId,
                loadId,
                carrier
            );
            Database.executeBatch(batch, 5);
        }
    }

    public class Request {
        @InvocableVariable(label='Content Document IDs')
        public List<String> contentDocumentIDs;

        @InvocableVariable(label='Linked Entity ID')
        public String linkedEntityId;

        @InvocableVariable(label='Selected Owner ID')
        public String selectedOwnerId;

        @InvocableVariable(label='Selected Profit Center ID')
        public String selectedProfitCenterId;

        @InvocableVariable(label='Selected Sell Rep ID')
        public String selectedSellRepId;

        @InvocableVariable(label='Selected Carrier VAT Number')
        public String selectedCarrierVAT;

        @InvocableVariable(label='Selected Carrier Name')
        public String selectedCarrierName;

        @InvocableVariable(label='Files Type')
        public String filesType;
    }
}