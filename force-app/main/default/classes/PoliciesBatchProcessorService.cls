@RestResource(urlMapping='/PoliciesProcessJSON/*')
global class PoliciesBatchProcessorService {
    @HttpPost
    global static String processJSON() {
        try {
            String endpoint = RestContext.request.requestURI.substringAfter(
                '/PoliciesProcessJSON/'
            );
            String response = '';
            if (endpoint == 'xml') {
                response = PoliciesBatchProcessorService.handleXml();
                return response;
            } else if (endpoint == 'main') {
                response = PoliciesBatchProcessorService.handleMain();
                return response;
            } else if (endpoint == 'elementary') {
                response = PoliciesBatchProcessorService.handleElementary();
                return response;
            } else {
                RestContext.response.statusCode = 404;
                response = 'נתיב לא מוכר !';
            }
            return response;
        } catch (Exception e) {
            RestContext.response.statusCode = 500;
            RestContext.response.responseBody = Blob.valueOf(
                'Error: ' + e.getMessage()
            );
            System.debug('Exception: ' + e);
            return 'Error: ' + e.getMessage();
        }
    }

    private static string handleXml() {
        Date snapshotDate = Date.today();

        // Format month as two digits
        String monthNum = String.valueOf(snapshotDate.month());
        if (monthNum.length() == 1) {
            monthNum = '0' + monthNum;
        }

        // Build formatted month string like "10/25"
        String monthString =
            monthNum +
            '/' +
            String.valueOf(snapshotDate.year()).substring(2);

        String jsonString = RestContext.request.requestBody.toString();
        Map<String, Object> root = (Map<String, Object>) JSON.deserializeUntyped(
            jsonString
        );

        String payloadId = String.valueOf(Crypto.getRandomLong());
        String loadId = (String) root.get('loadIdentifierId');
        String carrierId = (String) root.get('carrierId');
        // "לא ידוע" is a sentinel the Lambda sends when it cannot extract the
        // carrier from the Mislaka file. Passing it to getCarrierId would
        // substring-match the placeholder "לא ידוע" Account in SF and set every
        // policy to that wrong carrier. Treat it as null so PoliciesBatchProcessor
        // can fall back to loadIdentifier.Carrier__c.
        // "100000009" is the placeholder VAT the Lambda sends when it cannot
        // identify the real carrier from the file (maps to the "לא ידוע" Account).
        // "לא ידוע" is the Hebrew-string sentinel for the same condition.
        // Both must be skipped so PoliciesBatchProcessor can fall back to the
        // carrier recorded on the Load_Identifier.
        Account carrier = null;
        String trimmedCarrierId = carrierId == null ? '' : carrierId.trim();
        // "100000009" is the placeholder VAT the Lambda sends when it cannot
        // identify the real carrier from the Mislaka file (maps to the "לא ידוע"
        // Account in SF). "לא ידוע" is the Hebrew-string sentinel for the same
        // condition. Both must be skipped; we then fall back to parsing the
        // Mislaka carrier code out of the file name instead.
        Boolean isPlaceholderCarrier =
            trimmedCarrierId == '' ||
            trimmedCarrierId == '100000009' ||
            trimmedCarrierId == 'לא ידוע';
        if (!isPlaceholderCarrier) {
            carrier = ProFin.ProdukziaWrapper.getCarrierId(carrierId);
        }
        // Fallback: derive carrier from the Mislaka carrier code embedded in the
        // file name. Format: {uuid}_{mislakaCode}_{period}_{batchId}
        // The second underscore-delimited segment (after the UUID) is the code.
        if (carrier == null && String.isNotBlank(loadId)) {
            List<Load_Identifier__c> lids = [
                SELECT File_Name__c
                FROM Load_Identifier__c
                WHERE Id = :loadId
                LIMIT 1
            ];
            if (!lids.isEmpty() && String.isNotBlank(lids[0].File_Name__c)) {
                List<String> parts = lids[0].File_Name__c.split('_');
                // UUID is the first 5 segments (contains 4 hyphens → split by _ gives
                // more segments, but the Mislaka code is always the 6th token when the
                // UUID has no underscores — UUID format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
                // split by '_' gives exactly: [uuid, mislakaCode, period, batchId]
                if (parts.size() >= 2) {
                    String mislakaCode = parts[1];
                    Map<String, String> codeToVat = new Map<String, String>{
                        '1' => '520004078', // הראל
                        '2' => '512237744', // מגדל
                        '3' => '520024647', // כלל בריאות
                        '4' => '520023185', // פניקס
                        '6' => '512244146', // כלל חיים
                        '8' => '520042540', // מנורה
                        '9' => '513741017', // איילון
                        '16' => '520042177' // הכשרה
                    };
                    String vatFromCode = codeToVat.get(mislakaCode);
                    if (String.isNotBlank(vatFromCode)) {
                        carrier = ProFin.ProdukziaWrapper.getCarrierId(
                            vatFromCode
                        );
                    }
                }
            }
        }
        // 2) Extract payloadData as a raw list of maps
        List<Object> rawPayload = (List<Object>) root.get('payloadData');

        // 3) Re-serialize just that list and deserialize into your target type
        List<MislakaWrapper.Policy> policies = (List<MislakaWrapper.Policy>) JSON.deserialize(
            JSON.serialize(rawPayload),
            List<MislakaWrapper.Policy>.class
        );
        // Save each policy as its own staging record
        List<Policy_Staging__c> stageList = new List<Policy_Staging__c>();
        for (MislakaWrapper.Policy policy : policies) {
            Policy_Staging__c policyStagingRecord = new Policy_Staging__c();
            policyStagingRecord.Payload_Id__c = payloadId;
            policyStagingRecord.Snapshot_Date__c = snapshotDate;
            policyStagingRecord.Snapshot_Month__c = monthString;
            policyStagingRecord.Status__c = 'Processing';
            policyStagingRecord.Source__c = 'Prat';
            policyStagingRecord.Load_Identifier__c = loadId;
            policyStagingRecord.Policy_Json__c = JSON.serialize(policy, true); // suppressApexObjectNulls — fits 131,072 char cap
            stageList.add(policyStagingRecord);
        }

        insert stageList;

        Set<String> payloadsIds = new Set<String>();
        for (Policy_Staging__c stage : stageList) {
            payloadsIds.add(stage.Id);
        }
        // Access the loadIdentifierId and jsonPayload

        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            false,
            payloadsIds,
            payloadId,
            loadId,
            carrier
        );

        Id batchJobId = Database.executeBatch(batch, 5); // Specify batch size here

        // Return batch job ID for tracking
        RestContext.response.statusCode = 200;
        return 'Batch processing started successfully. Batch Job ID: ' +
            batchJobId;
    }

    private static String handleMain() {
        // Guard: if the flex queue is close to its 100-job cap, tell the caller
        // to back off (HTTP 429) rather than letting executeBatch() throw and
        // leave orphaned staging records behind.
        Integer pendingBatches = [
            SELECT COUNT()
            FROM AsyncApexJob
            WHERE
                Status IN ('Queued', 'Processing', 'Holding', 'Preparing')
                AND ApexClass.Name = 'PoliciesBatchProcessor'
        ];
        if (pendingBatches >= 80) {
            RestContext.response.statusCode = 429;
            return 'Batch queue near capacity (' +
                pendingBatches +
                ' pending). Retry after a delay.';
        }

        Date snapshotDate = Date.today();

        // Format month as two digits
        String monthNum = String.valueOf(snapshotDate.month());
        if (monthNum.length() == 1) {
            monthNum = '0' + monthNum;
        }

        // Build formatted month string like "10/25"
        String monthString =
            monthNum +
            '/' +
            String.valueOf(snapshotDate.year()).substring(2);

        String jsonString = RestContext.request.requestBody.toString();
        ProdukziaWrapper.PoliciesRequest wrapper = ProdukziaWrapper.parse(
            jsonString
        );
        String loadId = wrapper.loadIdentifierId;
        String carrierId = wrapper.carrierId;
        // Idempotency: Lambda sends a deterministic chunkId so retries don't
        // create duplicate Policy_Staging__c records. If a chunk with this id
        // already landed for this LID, return 200 OK without re-inserting.
        String payloadId = (wrapper.chunkId != null &&
            wrapper.chunkId != '')
            ? wrapper.chunkId
            : String.valueOf(Crypto.getRandomLong());
        Integer existing = [
            SELECT COUNT()
            FROM Policy_Staging__c
            WHERE Payload_Id__c = :payloadId AND Load_Identifier__c = :loadId
        ];
        if (existing > 0) {
            RestContext.response.statusCode = 200;
            return 'Duplicate chunk skipped (chunkId=' +
                payloadId +
                ', existing=' +
                existing +
                ')';
        }
        Account carrier = ProFin.ProdukziaWrapper.getCarrierId(carrierId);
        List<ProdukziaWrapper.PolicyPayload> payloadList = wrapper.payloadData;
        // Save each policy as its own staging record
        List<Policy_Staging__c> stageList = new List<Policy_Staging__c>();
        for (ProdukziaWrapper.PolicyPayload policy : wrapper.payloadData) {
            Policy_Staging__c policyStagingRecord = new Policy_Staging__c();
            policyStagingRecord.Payload_Id__c = payloadId;
            policyStagingRecord.Snapshot_Date__c = snapshotDate;
            policyStagingRecord.Snapshot_Month__c = monthString;
            policyStagingRecord.Status__c = 'Processing';
            policyStagingRecord.Source__c = 'Prat';
            policyStagingRecord.Load_Identifier__c = loadId;
            policyStagingRecord.Policy_Json__c = JSON.serialize(policy, true); // suppressApexObjectNulls — fits 131,072 char cap
            stageList.add(policyStagingRecord);
        }

        insert stageList;

        Set<String> payloadsIds = new Set<String>();
        for (Policy_Staging__c stage : stageList) {
            payloadsIds.add(stage.Id);
        }

        Boolean isElementary = (wrapper.isElementary == true);

        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true,
            isElementary,
            payloadsIds,
            payloadId,
            loadId,
            carrier
        );

        Id batchJobId = Database.executeBatch(batch, 5);

        RestContext.response.statusCode = 200;
        return 'Batch processing started successfully. Batch Job ID: ' +
            batchJobId;
    }

    // Dedicated endpoint for Elementary chunked uploads pushed by the
    // elementary-parser Lambda. Distinct from handleMain (which is the
    // Life/Prat endpoint) so the Elementary contract is owned by the URL
    // rather than by a per-chunk isElementary flag. This makes
    // Source__c='Elementary' and the PoliciesBatchProcessor's
    // isElementary=true correct by construction — callers don't have to
    // remember to send isElementary in the payload, and future maintainers
    // can't break Elementary by editing the Life writer.
    //
    // Shape mirrors handleMain but:
    //   - Source__c hardcoded to 'Elementary' (line ~292 below)
    //   - PoliciesBatchProcessor constructed with isElementary=true (~line 305)
    //   - wrapper.isElementary is ignored if the caller still happens to
    //     send it (the URL is authoritative).
    private static String handleElementary() {
        // Same back-pressure as handleMain: 429 when the flex queue is near
        // capacity, so the Lambda's retry layer can back off cleanly.
        Integer pendingBatches = [
            SELECT COUNT()
            FROM AsyncApexJob
            WHERE
                Status IN ('Queued', 'Processing', 'Holding', 'Preparing')
                AND ApexClass.Name = 'PoliciesBatchProcessor'
        ];
        if (pendingBatches >= 80) {
            RestContext.response.statusCode = 429;
            return 'Batch queue near capacity (' +
                pendingBatches +
                ' pending). Retry after a delay.';
        }

        Date snapshotDate = Date.today();
        String monthNum = String.valueOf(snapshotDate.month());
        if (monthNum.length() == 1) {
            monthNum = '0' + monthNum;
        }
        String monthString =
            monthNum +
            '/' +
            String.valueOf(snapshotDate.year()).substring(2);

        String jsonString = RestContext.request.requestBody.toString();
        ProdukziaWrapper.PoliciesRequest wrapper = ProdukziaWrapper.parse(
            jsonString
        );
        String loadId = wrapper.loadIdentifierId;
        String carrierId = wrapper.carrierId;
        // Same chunkId-based idempotency as handleMain.
        String payloadId = (wrapper.chunkId != null &&
            wrapper.chunkId != '')
            ? wrapper.chunkId
            : String.valueOf(Crypto.getRandomLong());
        Integer existing = [
            SELECT COUNT()
            FROM Policy_Staging__c
            WHERE Payload_Id__c = :payloadId AND Load_Identifier__c = :loadId
        ];
        if (existing > 0) {
            RestContext.response.statusCode = 200;
            return 'Duplicate chunk skipped (chunkId=' +
                payloadId +
                ', existing=' +
                existing +
                ')';
        }
        Account carrier = ProFin.ProdukziaWrapper.getCarrierId(carrierId);
        // ⚠️ WORKAROUND — QUICK FIX, NOT THE REAL SOLUTION. Needs proper handling.
        //
        // What this actually is: a single VAT string is overloaded to do TWO
        // jobs — (1) the PARSER ROUTING KEY (the elementary-parser's
        // VAT_TO_COMPANY_CODE picks which company parser to run) and (2) the SF
        // CARRIER ACCOUNT KEY (getCarrierId matches Account.Vat_Number__c). For
        // some carriers those two values diverge, so one VAT can't satisfy both:
        //   - ביטוח חקלאי: routing VAT 520027558 (in the LWC + parser) has NO SF
        //     Account; the real Account VAT is 570003152.
        //   - Ayalon/Migdal historically: pension VAT vs חברה-לביטוח VAT.
        // This map just papers over the divergence by retrying with the known
        // sibling VAT when the primary lookup returns null. It is brittle: every
        // new carrier whose routing VAT != Account VAT must be hand-added here,
        // and the pairs silently rot if either side's data changes.
        //
        // PROPER FIX (TODO): establish ONE source of truth for carrier identity —
        // e.g. the Lambda emits a stable company code, and SF maps code -> the
        // canonical insurance Account once — so the routing key and the Account
        // key are decoupled and this hardcoded VAT-pair map can be deleted.
        // Same dead-band-aid twin lives in FileUploadHandlerProdukzia (unused path).
        if (carrier == null && String.isNotBlank(carrierId)) {
            Map<String, String> vatAliases = new Map<String, String>{
                '512237744' => '520004896',
                '520004896' => '512237744',
                '513741017' => '520030677',
                '520030677' => '513741017',
                '520027558' => '570003152',
                '570003152' => '520027558'
            };
            String aliasVat = vatAliases.get(carrierId);
            if (String.isNotBlank(aliasVat)) {
                carrier = ProFin.ProdukziaWrapper.getCarrierId(aliasVat);
            }
        }
        List<Policy_Staging__c> stageList = new List<Policy_Staging__c>();
        for (ProdukziaWrapper.PolicyPayload policy : wrapper.payloadData) {
            Policy_Staging__c policyStagingRecord = new Policy_Staging__c();
            policyStagingRecord.Payload_Id__c = payloadId;
            policyStagingRecord.Snapshot_Date__c = snapshotDate;
            policyStagingRecord.Snapshot_Month__c = monthString;
            policyStagingRecord.Status__c = 'Processing';
            policyStagingRecord.Source__c = 'Elementary'; // hardcoded — URL is the contract
            policyStagingRecord.Load_Identifier__c = loadId;
            policyStagingRecord.Policy_Json__c = JSON.serialize(policy, true); // suppressApexObjectNulls — fits 131,072 char cap
            stageList.add(policyStagingRecord);
        }

        insert stageList;

        Set<String> payloadsIds = new Set<String>();
        for (Policy_Staging__c stage : stageList) {
            payloadsIds.add(stage.Id);
        }

        // Serialize launches per Load_Identifier__c to kill the duplicate-EP
        // race. The Lambda POSTs one upload's policies back in ~3 overlapping
        // chunks; launching a batch per chunk ran ~3 batches concurrently, and
        // two batches that both saw "not found" for the same policy both
        // INSERTed -> duplicate Elementary_Policy__c. Instead we claim the LID
        // under a FOR UPDATE lock: the first chunk launches ONE LID-scoped
        // batch and stamps its job Id; later same-LID chunks block on the lock,
        // see the stamp and back off (their staged rows are swept by the
        // running batch's start()/finish() re-scan). Different LIDs never
        // contend. The 429 guard above stays before the lock so an
        // over-capacity callback backs off without holding the row lock.
        List<Load_Identifier__c> lockedLoads = [
            SELECT Id, Elementary_Batch_Job_Id__c
            FROM Load_Identifier__c
            WHERE Id = :loadId
            FOR UPDATE
        ];
        if (lockedLoads.isEmpty()) {
            RestContext.response.statusCode = 200;
            return 'Elementary chunk staged; Load_Identifier ' +
                loadId +
                ' not found, no batch launched.';
        }
        Load_Identifier__c lockedLoad = lockedLoads[0];
        if (String.isNotBlank(lockedLoad.Elementary_Batch_Job_Id__c)) {
            // A batch for this upload is already claimed/running. The staged
            // rows will be processed by that batch (its finish() re-scans for
            // late chunks), so do NOT launch a second concurrent batch.
            RestContext.response.statusCode = 200;
            return 'Elementary chunk staged; batch already running for Load_Identifier ' +
                loadId +
                ' (Job ' +
                lockedLoad.Elementary_Batch_Job_Id__c +
                '). No new batch launched.';
        }

        // isElementary=true hardcoded — symmetric with Source__c above. The
        // batch's start() will scope to the whole Load_Identifier (all this
        // upload's Elementary staging rows) and execute() will route to
        // handleMainElementary -> ElementaryPratBuilder.
        PoliciesBatchProcessor batch = new PoliciesBatchProcessor(
            true, // isMain
            true, // isElementary
            payloadsIds,
            payloadId,
            loadId,
            carrier
        );

        Id batchJobId = Database.executeBatch(batch, 5);

        // Stamp the claim within the locked transaction so the next same-LID
        // chunk sees it and backs off.
        lockedLoad.Elementary_Batch_Job_Id__c = String.valueOf(batchJobId);
        update lockedLoad;

        RestContext.response.statusCode = 200;
        return 'Elementary batch processing started. Batch Job ID: ' +
            batchJobId;
    }
}