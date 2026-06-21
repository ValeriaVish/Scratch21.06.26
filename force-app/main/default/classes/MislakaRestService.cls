@RestResource(urlMapping='/MislakaRestService/*')
global class MislakaRestService {
    @HttpPost
    global static String MislakaRestService() {
        try {
            String endpoint = RestContext.request.requestURI.substringAfter(
                '/MislakaRestService/'
            );
            String response = '';
            if (endpoint == '9100') {
                response = MislakaRestService.handle9100();
                RestContext.response.statusCode = 200;
            } else if (endpoint == '2100') {
                response = MislakaRestService.handle2100();
                RestContext.response.statusCode = 200;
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

    private static string handle9100() {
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
        MislakaWrapper wrapper = MislakaWrapper.parse(jsonString);
        String payloadId = String.valueOf(Crypto.getRandomLong());
        String loadId;
        String mislakaNumber;
        String productType;
        Account carrier = ProFin.ProdukziaWrapper.getCarrierId(
            wrapper.carrierVatId
        );
        if (String.isNotBlank(wrapper.loadId)) {
            loadId = wrapper.loadId;
        }
        if (String.isNotBlank(wrapper.mislakaNumber)) {
            mislakaNumber = wrapper.mislakaNumber;
        }
        if (String.isNotBlank(wrapper.productType)) {
            productType = wrapper.productType;
        }

        List<Policy_Staging__c> stageList = new List<Policy_Staging__c>();
        Integer MAX_CHARS = 131000;
        for (MislakaWrapper.policy policy : wrapper.policies) {
            String serialized = JSON.serialize(policy, true); // suppressApexObjectNulls — keeps Policy_Json__c under the 131,000-char split threshold
            Policy_Staging__c policyStagingRecord = new Policy_Staging__c(
                Payload_Id__c = payloadId,
                Status__c = 'Processing',
                // 9100 ingestion is tagged with the 'Mislaka' value (whose
                // picklist label is "Mislaka 9100"); 2100 carrier responses
                // use 'Mislaka_2100'. Both are the only valid Source__c values
                // for the Mislaka paths — Source__c is a RESTRICTED picklist,
                // so writing an unlisted value (e.g. 'Mislaka_9100') throws
                // INVALID_OR_NULL_FOR_RESTRICTED_PICKLIST on insert.
                Source__c = 'Mislaka',
                Mislaka_Number__c = mislakaNumber,
                Snapshot_Date__c = snapshotDate,
                Snapshot_Month__c = monthString,
                Load_Identifier__c = loadId
            );

            if (
                policy.MISPAR_POLISA_O_HESHBON != null &&
                !String.isEmpty(policy.MISPAR_POLISA_O_HESHBON)
            ) {
                policyStagingRecord.Policy_Number__c = policy.MISPAR_POLISA_O_HESHBON;
            }

            if (serialized.length() <= MAX_CHARS) {
                policyStagingRecord.Policy_Json__c = serialized;
            } else {
                System.debug(
                    LoggingLevel.ERROR,
                    '{ "event": "policy_json_split", "source": "MislakaRestService.handle9100", "load_identifier": "' +
                        loadId +
                        '", "len": ' +
                        serialized.length() +
                        ', "max": ' +
                        MAX_CHARS +
                        ' }'
                );
                policyStagingRecord.Policy_Json__c = serialized.substring(
                    0,
                    MAX_CHARS
                );
                policyStagingRecord.Policy_Json_Overflow__c = serialized.substring(
                    MAX_CHARS
                );
                policyStagingRecord.Is_Json_Split__c = true;
            }
            stageList.add(policyStagingRecord);
        }

        insert stageList;

        Id policyRecordTypeId = MislakaWrapper.getProductRecordTypeId(
            productType
        );

        MislakaBatchController batch = new MislakaBatchController(
            payloadId,
            loadId,
            productType,
            carrier
        );

        Id batchJobId = Database.executeBatch(batch, 15);
        return 'Mislaka processing 9100 started successfully. Batch Job ID: ' +
            batchJobId;
    }

    private static string handle2100() {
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
        MislakaWrapper wrapper = MislakaWrapper.parse(jsonString);
        String payloadId = String.valueOf(Crypto.getRandomLong());
        String loadId;
        String mislakaNumber;
        Account carrier = ProFin.ProdukziaWrapper.getCarrierId(
            wrapper.carrierVatId
        );
        if (String.isNotBlank(wrapper.loadId)) {
            loadId = wrapper.loadId;
        }
        if (String.isNotBlank(wrapper.mislakaNumber)) {
            mislakaNumber = wrapper.mislakaNumber;
        }

        // Tag the staging based on the ORIGINATING event type, not the
        // response format. Carrier responses always come back as 2100
        // documents, even when triggered by a 9100 request (button flow
        // on Contact/Lead, or a manually-uploaded 9100 file). The
        // Load_Identifier captured at request time carries Event_Type__c
        // = '9100' for those cases, so a quick lookup is enough to pick
        // the right Source__c without changing the rest of the path.
        String stagingSource = 'Mislaka_2100';
        if (String.isNotBlank(loadId)) {
            try {
                List<Load_Identifier__c> origin = [
                    SELECT Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Id = :loadId
                    LIMIT 1
                ];
                if (!origin.isEmpty() && origin[0].Event_Type__c == '9100') {
                    // Use the valid 9100 picklist value ('Mislaka'), not the
                    // unlisted 'Mislaka_9100' which would fail the restricted
                    // picklist insert below.
                    stagingSource = 'Mislaka';
                }
            } catch (Exception e) {
                // Bad loadId — fall through with the default 'Mislaka_2100'.
                // Don't fail the whole ingestion just because the origin
                // lookup couldn't run.
            }
        }

        Integer MAX_CHARS = 131000;
        List<Policy_Staging__c> stageList = new List<Policy_Staging__c>();
        for (MislakaWrapper.policy policy : wrapper.policies) {
            String serialized = JSON.serialize(policy, true); // suppressApexObjectNulls — keeps Policy_Json__c under the 131,000-char split threshold
            Policy_Staging__c policyStagingRecord = new Policy_Staging__c(
                Payload_Id__c = payloadId,
                Status__c = 'Processing',
                Source__c = stagingSource,
                Mislaka_Number__c = mislakaNumber,
                Snapshot_Date__c = snapshotDate,
                Snapshot_Month__c = monthString,
                Load_Identifier__c = loadId
            );
            if (
                policy.MISPAR_POLISA_O_HESHBON != null &&
                !String.isEmpty(policy.MISPAR_POLISA_O_HESHBON)
            ) {
                policyStagingRecord.Policy_Number__c = policy.MISPAR_POLISA_O_HESHBON;
            }
            if (serialized.length() <= MAX_CHARS) {
                policyStagingRecord.Policy_Json__c = serialized;
            } else {
                System.debug(
                    LoggingLevel.ERROR,
                    '{ "event": "policy_json_split", "source": "MislakaRestService.handle2100", "load_identifier": "' +
                        loadId +
                        '", "len": ' +
                        serialized.length() +
                        ', "max": ' +
                        MAX_CHARS +
                        ' }'
                );
                // Split into main + overflow
                policyStagingRecord.Policy_Json__c = serialized.substring(
                    0,
                    MAX_CHARS
                );
                policyStagingRecord.Policy_Json_Overflow__c = serialized.substring(
                    MAX_CHARS
                );
                policyStagingRecord.Is_Json_Split__c = true;
            }
            stageList.add(policyStagingRecord);
        }

        insert stageList;

        MislakaBatchController batch = new MislakaBatchController(
            payloadId,
            loadId,
            '',
            carrier
        );

        Id batchJobId = Database.executeBatch(batch, 15);
        return 'Mislaka processing 2100 started successfully. Batch Job ID: ' +
            batchJobId;
    }
}