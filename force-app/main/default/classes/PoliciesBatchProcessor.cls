global class PoliciesBatchProcessor implements Database.Batchable<SObject>, Database.Stateful {
    private Boolean isMain;
    private Boolean isElementary;
    private Set<String> payloadsIds;
    private String payloadId;
    private String loadId;
    private Account carrier;
    PratBuilder builder = new PratBuilder();
    ElementaryPratBuilder elementaryBuilder = new ElementaryPratBuilder();
    MislakaBuilder mislakaBuilder = new MislakaBuilder();
    private List<SObject> fallBackList = new List<SObject>();
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

    // PFS-400: cross-customer policy collision tracking. Stateful so totals
    // and the log survive across execute() chunks.
    private Integer pfs400TotalRows = 0;
    private Integer pfs400DivergenceRows = 0;
    private List<String> pfs400CollisionLog = new List<String>();

    // Forward-progress counter for the Elementary serialized-batch chain.
    // Counts staging rows this batch instance transitioned OUT of 'Processing'
    // (marked Complete). finish() only re-launches a follow-on Elementary batch
    // when this is > 0, so a wedged run that processed zero rows (e.g. a
    // repeated governor-limit kill that leaves rows in Processing) can never
    // spawn an infinite chain. Stateful, so it accumulates across this
    // instance's execute() chunks. @TestVisible so the re-scan guard can be
    // exercised deterministically (single-transaction tests can't simulate a
    // row staged after start()'s snapshot).
    @TestVisible
    private Integer elementaryRowsCompleted = 0;

    // Fault-injection hook for PoliciesBatchProcessorTest. Forces finish() to
    // throw so we can prove the persisted-failure error sink works. The flag
    // is only honored when Test.isRunningTest() is true, so production code
    // can never trip it.
    @TestVisible
    private static Boolean throwInFinishForTest = false;

    // Fault-injection hook for testHandleNotMain_PersistsFailureOnException.
    // Same safety guarantee as throwInFinishForTest — only honored when
    // Test.isRunningTest() is true.
    @TestVisible
    private static Boolean throwInHandleNotMainForTest = false;

    public PoliciesBatchProcessor(
        Boolean isMain,
        Set<String> payloadsIds,
        String payloadId,
        String loadId,
        Account carrier
    ) {
        this.isMain = isMain;
        this.isElementary = false;
        this.payloadsIds = payloadsIds;
        this.payloadId = payloadId;
        this.loadId = loadId;
        this.carrier = carrier;
    }

    public PoliciesBatchProcessor(
        Boolean isMain,
        Boolean isElementary,
        Set<String> payloadsIds,
        String payloadId,
        String loadId,
        Account carrier
    ) {
        this.isMain = isMain;
        this.isElementary = isElementary;
        this.payloadsIds = payloadsIds;
        this.payloadId = payloadId;
        this.loadId = loadId;
        this.carrier = carrier;
    }

    global Iterable<SObject> start(Database.BatchableContext bc) {
        // Elementary path: scope to the WHOLE Load_Identifier (every Elementary
        // staging row for this upload), not the single chunk's payloadsIds.
        // handleElementary now launches exactly ONE batch per Load_Identifier
        // (serialized via the FOR-UPDATE claim on Elementary_Batch_Job_Id__c),
        // so this batch's execute() chunks run sequentially over all the
        // upload's rows. Each chunk commits before the next, so chunk N's
        // Phase-B re-query sees chunk N-1's committed inserts and UPDATEs
        // instead of duplicating — closing the cross-transaction dup-EP race.
        if (isElementary == true) {
            return Database.getQueryLocator(
                [
                    SELECT Id, Payload_ID__c, Policy_Json__c, Retry_Count__c
                    FROM Policy_Staging__c
                    WHERE
                        Load_Identifier__c = :loadId
                        AND Status__c = 'Processing'
                        AND Source__c = 'Elementary'
                ]
            );
        }

        // Life / Mislaka path UNCHANGED: per-chunk scope on Payload_ID__c +
        // payloadsIds (one batch per chunk). Source__c='Prat' for these loads.
        return Database.getQueryLocator(
            [
                SELECT Id, Payload_ID__c, Policy_Json__c, Retry_Count__c
                FROM Policy_Staging__c
                WHERE
                    Payload_ID__c = :payloadId
                    AND Status__c = 'Processing'
                    AND Source__c = 'Prat'
                    AND Id IN :payloadsIds
            ]
        );
    }

    global void execute(Database.BatchableContext bc, SObject[] scope) {
        try {
            List<Load_Identifier__c> loadIdentifiers = [
                SELECT
                    Id,
                    Name,
                    File_Name__c,
                    Carrier__c,
                    Selected_Carrier__c,
                    Load_Status__c,
                    Potential__c,
                    Event_Type__c,
                    Selected_Owner__c,
                    Selected_Profit_Center__c,
                    Selected_Sell_Rep__c,
                    // Upload-start anchor for the brownfield-seed pre-UPLOAD vs
                    // pre-CHUNK discrimination in handleMainElementary. Each
                    // produkzia upload creates a FRESH Load_Identifier
                    // (FileUploadHandlerProdukzia line 96: `new Load_Identifier__c()`),
                    // so this CreatedDate is the moment THIS upload began. Any EP
                    // created by THIS upload (in any chunk or the chained late-chunk
                    // batch) has CreatedDate >= this; a genuine prior-month EP has
                    // CreatedDate < this. Survives the finish()-chained new batch
                    // instance (it is a persisted audit field, unlike Stateful members).
                    CreatedDate
                FROM Load_Identifier__c
                WHERE Id = :loadId
                LIMIT 1
            ];

            if (loadIdentifiers.isEmpty()) {
                pub.publishNotification(
                    'לא קיים במערכת לוג עם המזהה שהגיעה בבקשה: ' + loadId,
                    null,
                    null,
                    null
                );
            }

            Load_Identifier__c loadIdentifier = loadIdentifiers[0];

            // If the Lambda didn't resolve a carrier (e.g. unknown VAT or proprietary
            // file format / sentinel), prefer the carrier the user explicitly selected
            // on the upload screen (Selected_Carrier__c), then fall back to the
            // filename-matched Carrier__c.
            if (carrier == null) {
                Id fallbackId = loadIdentifier.Selected_Carrier__c != null
                    ? loadIdentifier.Selected_Carrier__c
                    : loadIdentifier.Carrier__c;
                if (fallbackId != null) {
                    List<Account> fallbackCarriers = [
                        SELECT Id, Name, Vat_Number__c
                        FROM Account
                        WHERE Id = :fallbackId
                        LIMIT 1
                    ];
                    if (!fallbackCarriers.isEmpty()) {
                        carrier = fallbackCarriers[0];
                    }
                }
            }

            // Skip no-op update — parallel chunks writing identical values trigger UNABLE_TO_LOCK_ROW.
            Boolean needsUpdate = false;
            if (loadIdentifier.Load_Status__c != 'Processing') {
                loadIdentifier.Load_Status__c = 'Processing';
                needsUpdate = true;
            }
            if (
                carrier != null &&
                carrier.Id != null &&
                loadIdentifier.Carrier__c != carrier.Id
            ) {
                loadIdentifier.Carrier__c = carrier.Id;
                needsUpdate = true;
            }
            if (needsUpdate) {
                update loadIdentifier;
            }

            if (!isMain) {
                handleNotMain(scope, loadIdentifier, carrier);
                return;
            } else if (isElementary == true) {
                handleMainElementary(scope, loadIdentifier, carrier);
                return;
            } else {
                handleMain(scope, loadIdentifier, carrier);
                return;
            }
        } catch (Exception e) {
            Id inputRecordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
                .get('Prat')
                .getRecordTypeId();

            System.enqueueJob(
                new ErrorLoggingQueueable(
                    loadId,
                    e.getMessage(),
                    inputRecordTypeId
                )
            );

            System.Debug('Error: ' + e.getMessage());

            pub.publishNotification(e.getMessage(), loadId, null, null);

            // Mark every staging record in this chunk as Failed so they don't
            // remain in 'Processing' forever when the handle* method throws
            // (e.g. carrier null guard). Without this, finish() sees no failed
            // Input_From_External_System__c rows and falsely marks the LID
            // 'Completed' even though zero policies were ingested.
            List<Policy_Staging__c> failedStaging = new List<Policy_Staging__c>();
            for (SObject s : scope) {
                Policy_Staging__c sr = (Policy_Staging__c) s;
                sr.Status__c = 'Failed';
                sr.Error_Message__c = trim255(e.getMessage());
                sr.Retry_Count__c = (sr.Retry_Count__c == null
                    ? 1
                    : sr.Retry_Count__c + 1);
                failedStaging.add(sr);
            }
            if (!failedStaging.isEmpty()) {
                Database.update(failedStaging, false);
                // Forward progress: a thrown chunk still flips its rows out of
                // 'Processing' (to 'Failed'), so the Elementary serialized chain
                // terminates — a poison chunk Fails rather than looping forever.
                elementaryRowsCompleted += failedStaging.size();
            }
        }
    }

    // Holds the identifier sets collected from a chunk of "not main" staging
    // payloads, used to bulk-load existing Agents/Accounts/Contacts/Policies.
    @TestVisible
    private class NonMainIdentifierSets {
        public Set<String> accountIds = new Set<String>();
        public Set<String> contactIds = new Set<String>();
        public Set<String> insuredOnpoliciesIds = new Set<String>();
        public Set<String> policyIds = new Set<String>();
        public Set<String> agentIds = new Set<String>();
        public Set<String> employersIds = new Set<String>();
    }

    // A "usable" external identifier is non-blank and not an all-zeros sentinel
    // ('0', '000', '000000000', ...). Israeli MoF files use both '' and
    // zero-strings to mean "no real id". Either value, bound into the bulk
    // `WHERE National_ID__c IN :ids OR Batch_External_ID__c IN :ids` lookups in
    // handleNotMain, degenerates to `IN ('')` / `IN ('000')` and matches every
    // blank/sentinel-id record (~the whole table on a large org), throwing
    // "Too many query rows: 50001" and rolling back the entire chunk.
    @TestVisible
    private static Boolean isUsableId(String value) {
        return String.isNotBlank(value) && value.replace('0', '').length() > 0;
    }

    // Strip leading zeros from a numeric string so brownfield contacts whose
    // Batch_External_ID__c was stored un-padded (pre-validation-rule) can be
    // found by Phase B SOQL alongside the normalized version. Non-numeric or
    // all-zero strings are returned untouched.
    private static String stripLeadingZeros(String id) {
        if (String.isBlank(id) || !id.trim().isNumeric()) return id;
        try {
            Long l = Long.valueOf(id.trim());
            return l == 0 ? id : String.valueOf(l);
        } catch (Exception e) {
            return id;
        }
    }

    // Add both the normalized (padded) and the raw (stripped-zero) form of a
    // national ID to the given set so Phase B SOQL catches brownfield records
    // that were stored with the un-padded 8-digit value.
    private static void addWithRaw(Set<String> ids, String normalizedId) {
        ids.add(normalizedId);
        String raw = stripLeadingZeros(normalizedId);
        if (raw != normalizedId) {
            ids.add(raw);
        }
    }

    // Collect the holder/insured/beneficiary/employer/agent/policy identifiers
    // from the staging payloads for the bulk lookups in handleNotMain. Blank and
    // all-zeros identifiers are excluded (see isUsableId) so they can never turn
    // a lookup into a full-table scan.
    @TestVisible
    private static NonMainIdentifierSets collectNonMainIdentifierSets(
        List<SObject> scope
    ) {
        NonMainIdentifierSets ids = new NonMainIdentifierSets();
        for (SObject s : scope) {
            Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
            MislakaWrapper.Policy policy = (MislakaWrapper.Policy) JSON.deserialize(
                stagingRecord.Policy_Json__c,
                MislakaWrapper.Policy.class
            );
            policy.normalizeIds();
            if (
                policy.YeshutLakoach != null &&
                isUsableId(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH)
            ) {
                addWithRaw(ids.accountIds, policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH);
                addWithRaw(ids.contactIds, policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH);
            }
            if (isUsableId(policy.MISPAR_POLISA_NAKI)) {
                ids.policyIds.add(policy.MISPAR_POLISA_NAKI);
            }
            if (isUsableId(policy.MPR_MEFITZ_BE_YATZRAN)) {
                ids.agentIds.add(policy.MPR_MEFITZ_BE_YATZRAN);
            }

            if (policy.YeshutMaasik != null && !policy.YeshutMaasik.isEmpty()) {
                for (MislakaWrapper.YeshutMaasik maasik : policy.YeshutMaasik) {
                    if (isUsableId(maasik.MISPAR_MEZAHE_MAASIK)) {
                        ids.employersIds.add(maasik.MISPAR_MEZAHE_MAASIK);
                    }
                }
            }

            if (policy.Kisuim != null && !policy.Kisuim.isEmpty()) {
                for (MislakaWrapper.Kisui cover : policy.Kisuim) {
                    if (cover.Mutav != null && !cover.Mutav.isEmpty()) {
                        for (MislakaWrapper.Mutav mutav : cover.Mutav) {
                            if (isUsableId(mutav.MISPAR_ZIHUY_MUTAV)) {
                                addWithRaw(
                                    ids.insuredOnpoliciesIds,
                                    mutav.MISPAR_ZIHUY_MUTAV
                                );
                            }
                        }
                    }
                }
            }
        }
        return ids;
    }

    private void handleNotMain(
        SObject[] scope,
        Load_Identifier__c log,
        Account carrier
    ) {
        try {
            if (Test.isRunningTest() && throwInHandleNotMainForTest) {
                throw new PoliciesBatchProcessorException(
                    'Forced handleNotMain failure for test'
                );
            }
            // Extract identifier sets from the staging payloads. Blank/null
            // identifiers are excluded inside collectNonMainIdentifierSets so a
            // missing beneficiary/employer/agent id can never reach the bulk
            // `WHERE National_ID__c IN :ids OR Batch_External_ID__c IN :ids`
            // lookups below as `IN ('')` — which would match every blank-id
            // record (~the whole table on a large org) and throw
            // "Too many query rows: 50001", rolling back the chunk.
            NonMainIdentifierSets ids = collectNonMainIdentifierSets(scope);
            Set<String> accountIds = ids.accountIds;
            Set<String> contactIds = ids.contactIds;
            Set<String> insuredOnpoliciesIds = ids.insuredOnpoliciesIds;
            Set<String> policyIds = ids.policyIds;
            Set<String> agentIds = ids.agentIds;
            Set<String> employersIds = ids.employersIds;

            // Query existing records in bulk
            Map<String, Agent_Number__c> existingAgents = new Map<String, Agent_Number__c>(
                [
                    SELECT
                        Id,
                        Agent_Number_in_the_Insure__c,
                        Contact_Person_Joint_Agent_Name__c
                    FROM Agent_Number__c
                    WHERE Agent_Number_in_the_Insure__c IN :agentIds
                ]
            );

            Map<String, Agent_Number__c> agentsByAgentNumber = new Map<String, Agent_Number__c>();

            for (Agent_Number__c agent : existingAgents.values()) {
                agentsByAgentNumber.put(
                    String.valueOf(agent.Agent_Number_in_the_Insure__c),
                    agent
                );
            }

            // Query existing records in bulk
            Map<String, Account> existingEmployers = new Map<String, Account>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Account
                    WHERE
                        National_ID__c IN :employersIds
                        OR Batch_External_ID__c IN :employersIds
                ]
            );

            Map<String, Account> employersByExternalId = new Map<String, Account>();
            for (Account employer : existingEmployers.values()) {
                employersByExternalId.put(
                    employer.Batch_External_ID__c,
                    employer
                );
            }

            // Query existing records in bulk
            Map<String, Account> existingAccounts = new Map<String, Account>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Account
                    WHERE
                        National_ID__c IN :accountIds
                        OR Batch_External_ID__c IN :accountIds
                ]
            );

            Map<String, Account> accountsByExternalId = new Map<String, Account>();
            for (Account acc : existingAccounts.values()) {
                putAccountByKey(accountsByExternalId, acc);
            }

            Map<String, Contact> existingContacts = new Map<String, Contact>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Contact
                    WHERE
                        National_ID__c IN :contactIds
                        OR Batch_External_ID__c IN :contactIds
                ]
            );

            Map<String, Contact> contactsByExternalId = new Map<String, Contact>();
            for (Contact con : existingContacts.values()) {
                putContactByKey(contactsByExternalId, con);
            }

            Map<String, Contact> existingInsuredOnPolicies = new Map<String, Contact>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Contact
                    WHERE
                        National_ID__c IN :insuredOnpoliciesIds
                        OR Batch_External_ID__c IN :insuredOnpoliciesIds
                ]
            );

            Map<String, Contact> insuredOnPoliciesByExternalId = new Map<String, Contact>();
            for (Contact con : existingInsuredOnPolicies.values()) {
                insuredOnPoliciesByExternalId.put(con.National_ID__c, con);
            }

            Map<String, Life_Policy__c> existingPolicies = new Map<String, Life_Policy__c>(
                [
                    SELECT
                        Id,
                        Batch_External_ID__c,
                        Policy_Number__c,
                        Policy_Number_Normalized__c,
                        Household__c,
                        Household__r.National_ID__c,
                        Insured_Person__c,
                        Insured_Person__r.National_ID__c
                    FROM Life_Policy__c
                    WHERE
                        Policy_Number_Normalized__c IN :policyIds
                        OR Batch_External_ID__c IN :policyIds
                ]
            );

            Map<String, Life_Policy__c> policiesByExternalId = new Map<String, Life_Policy__c>();

            for (Life_Policy__c pol : existingPolicies.values()) {
                policiesByExternalId.put(pol.Policy_Number_Normalized__c, pol);
            }

            List<SObject> chiledObjectToDelete = new List<SObject>();
            List<Account> accountsToInsert = new List<Account>();
            List<Account> employersToInsert = new List<Account>();
            List<Employer_to_Lead__c> employersToLeadInsert = new List<Employer_to_Lead__c>();
            List<Employer_to_Life_Policy__c> employersToLifePoliciesInsert = new List<Employer_to_Life_Policy__c>();
            List<Contact> contactsToInsert = new List<Contact>();
            List<Life_Policy__c> policiesToInsert = new List<Life_Policy__c>();
            List<Life_Policy__c> policiesToUpdate = new List<Life_Policy__c>();
            // Intra-batch dedup: key = policyNumber__nationalId (composite).
            // Prevents duplicate inserts when the same policy+customer appears
            // twice in one chunk. Policy number alone is NOT a duplicate signal —
            // the same number can legitimately exist for different customers.
            Map<String, Life_Policy__c> newPoliciesMap = new Map<String, Life_Policy__c>();
            List<Yield__c> yieldToInsert = new List<Yield__c>();
            List<Loan__c> loanToInsert = new List<Loan__c>();
            List<Power_of_Attorney_Details__c> powerOfAttorneyDetailsToInsert = new List<Power_of_Attorney_Details__c>();
            List<Claim__c> claimToInsert = new List<Claim__c>();
            List<Balance_Detail__c> balanceDetailsToInsert = new List<Balance_Detail__c>();
            List<Collection__c> collectionToInsert = new List<Collection__c>();
            List<Employment_Detail__c> employmentDetailToInsert = new List<Employment_Detail__c>();
            List<Retirement_Balance__c> RetirementBalanceToInsert = new List<Retirement_Balance__c>();
            List<Kupa__c> kupaToInsert = new List<Kupa__c>();
            List<Deposit__c> depositToInsert = new List<Deposit__c>();
            List<Investment_Route__c> investmentToInsert = new List<Investment_Route__c>();
            List<Last_Deposit_Details__c> lastDepositDetailsToInsert = new List<Last_Deposit_Details__c>();
            List<Details_of_Last_Deposit__c> DetailsOflastDepositToInsert = new List<Details_of_Last_Deposit__c>();
            List<Deposit_Details_from_Start_of_Year__c> depositDetailsFromStartOfYearToInsert = new List<Deposit_Details_from_Start_of_Year__c>();
            List<Annual_Deposits__c> annualDepositsToInsert = new List<Annual_Deposits__c>();
            List<Withdrawal_Transfer__c> withdrawalTransferToInsert = new List<Withdrawal_Transfer__c>();
            List<Arrears__c> arrearsToInsert = new List<Arrears__c>();
            List<Reported_Month_Actual_Expenses__c> expenseToInsert = new List<Reported_Month_Actual_Expenses__c>();
            List<Balance_Details_for_End_of_Previous_Year__c> balanceEndYearToInsert = new List<Balance_Details_for_End_of_Previous_Year__c>();
            List<Management_Fee__c> managmentFeeToInsert = new List<Management_Fee__c>();
            List<Balance__c> balanceToInsert = new List<Balance__c>();
            List<Period_Balance_Details__c> periodBalanceToInsert = new List<Period_Balance_Details__c>();
            List<Liquidity_and_Benefit__c> liquidityBenefitBalanceToInsert = new List<Liquidity_and_Benefit__c>();
            List<Other_Balances__c> otherBalancesToInsert = new List<Other_Balances__c>();
            List<Insured_Person_on_Policy__c> insuredPersonOnPoliciesToInsert = new List<Insured_Person_on_Policy__c>();
            List<Policy_Coverage__c> coversToInsert = new List<Policy_Coverage__c>();
            List<Input_From_External_System__c> inputsToInsert = new List<Input_From_External_System__c>();
            List<Policy_Staging__c> stagingRecordsToUpdate = new List<Policy_Staging__c>();

            for (SObject s : scope) {
                Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
                try {
                    MislakaWrapper.Policy policy = (MislakaWrapper.Policy) JSON.deserialize(
                        stagingRecord.Policy_Json__c,
                        MislakaWrapper.Policy.class
                    );
                    policy.normalizeIds();

                    Id policyRecordTypeId = MislakaWrapper.getProductRecordTypeId(
                        (!String.isBlank(policy.productType))
                            ? policy.productType
                            : null
                    );

                    Account acc = accountsByExternalId.get(
                        policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                    );
                    if (acc == null) {
                        acc = mislakaBuilder.createAccount(
                            policy.YeshutLakoach
                        );
                        accountsToInsert.add(acc);
                        putAccountByKey(accountsByExternalId, acc);
                    }

                    Contact insured = contactsByExternalId.get(
                        policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                    );

                    if (insured == null) {
                        insured = mislakaBuilder.createContact(
                            policy.YeshutLakoach,
                            acc
                        );
                        contactsToInsert.add(insured);
                        putContactByKey(contactsByExternalId, insured);
                    }

                    // PFS-400: confirm the matched policy belongs to this
                    // row's customer before treating it as an update. A policy
                    // number can repeat across customers; updating the wrong
                    // record silently moves it from Customer A to Customer B.
                    String inboundNationalId = (policy.YeshutLakoach != null)
                        ? policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                        : null;

                    // PFS-400: prefer customer-namespaced key for reimport
                    // reconciliation; fall back to the bare key.
                    String policyKey = String.isNotBlank(inboundNationalId)
                        ? policy.MISPAR_POLISA_NAKI + '__' + inboundNationalId
                        : policy.MISPAR_POLISA_NAKI;
                    Life_Policy__c lifePolicy = policiesByExternalId.get(
                        policyKey
                    );
                    if (lifePolicy == null) {
                        lifePolicy = policiesByExternalId.get(
                            policy.MISPAR_POLISA_NAKI
                        );
                    }

                    pfs400TotalRows++;
                    Boolean pfs400Divergence = false;
                    if (lifePolicy != null) {
                        Boolean belongsToThisRow = lifePolicyBelongsToCustomer(
                            lifePolicy,
                            acc,
                            inboundNationalId
                        );
                        if (!belongsToThisRow) {
                            Boolean isOrphan = (lifePolicy.Household__c ==
                            null &&
                            lifePolicy.Insured_Person__c == null);
                            String entry;
                            if (isOrphan) {
                                entry =
                                    'Policy ' +
                                    policy.MISPAR_POLISA_NAKI +
                                    ': creating new record alongside orphan ' +
                                    lifePolicy.Id +
                                    ' under inbound customer ' +
                                    inboundNationalId;
                            } else {
                                entry =
                                    'Policy ' +
                                    policy.MISPAR_POLISA_NAKI +
                                    ': existing record ' +
                                    lifePolicy.Id +
                                    ' belongs to Household ' +
                                    lifePolicy.Household__c +
                                    '; creating new record under inbound customer ' +
                                    inboundNationalId;
                            }
                            pfs400CollisionLog.add(entry);
                            pfs400DivergenceRows++;
                            lifePolicy = null; // force INSERT branch
                            pfs400Divergence = true;
                        }
                    }

                    // Intra-batch dedup: if both policy number AND national ID
                    // match a record already created in this chunk, it is a true
                    // duplicate — skip it. Same policy number with a different
                    // national ID is a legitimate different-customer record and
                    // must NOT be skipped.
                    if (lifePolicy == null) {
                        lifePolicy = newPoliciesMap.get(policyKey);
                        if (lifePolicy != null) {
                            // True duplicate within this batch chunk — skip.
                            lifePolicy = null;
                            stagingRecord.Status__c = 'Complete';
                            stagingRecordsToUpdate.add(stagingRecord);
                            continue;
                        }
                    }

                    if (lifePolicy == null) {
                        lifePolicy = mislakaBuilder.createPolicy(
                            policy,
                            acc,
                            insured,
                            null,
                            carrier,
                            policyRecordTypeId,
                            agentsByAgentNumber,
                            log,
                            'Insurance Company'
                        );
                        // Always namespace the external ID by policy+customer so
                        // the same policy number for different insureds stays unique.
                        if (
                            lifePolicy != null &&
                            String.isNotBlank(inboundNationalId)
                        ) {
                            lifePolicy.Batch_External_ID__c = policyKey;
                        }
                        policiesToInsert.add(lifePolicy);
                        newPoliciesMap.put(policyKey, lifePolicy);
                    } else {
                        // PFS-400: preserve namespaced Batch_External_ID__c
                        // across the UPDATE (see handleMain note).
                        String preservedExternalId = lifePolicy.Batch_External_ID__c;
                        lifePolicy = mislakaBuilder.createPolicy(
                            policy,
                            acc,
                            insured,
                            lifePolicy,
                            carrier,
                            policyRecordTypeId,
                            agentsByAgentNumber,
                            log,
                            'Insurance Company'
                        );
                        if (lifePolicy != null) {
                            if (
                                String.isNotBlank(preservedExternalId) &&
                                preservedExternalId.contains('__')
                            ) {
                                // already namespaced — preserve as-is
                                lifePolicy.Batch_External_ID__c = preservedExternalId;
                            } else if (String.isNotBlank(inboundNationalId)) {
                                // migrate bare key to policy+customer namespace
                                lifePolicy.Batch_External_ID__c =
                                    policy.MISPAR_POLISA_NAKI +
                                    '__' +
                                    inboundNationalId;
                            }
                            policiesToUpdate.add(lifePolicy);
                        }
                        chiledObjectToDelete.addAll(
                            builder.deleteRelatedPolicyChildren(lifePolicy.Id)
                        );
                    }

                    if (
                        policy.YeshutMaasik != null &&
                        !policy.YeshutMaasik.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.YeshutMaasik maasik : policy.YeshutMaasik
                        ) {
                            Account employer = employersByExternalId.get(
                                maasik.MISPAR_MEZAHE_MAASIK
                            );
                            if (employer == null) {
                                List<SObject> employerList = mislakaBuilder.handleEmployer(
                                    maasik,
                                    insured,
                                    lifePolicy,
                                    log,
                                    null
                                );
                                for (SObject employerObject : employerList) {
                                    if (employerObject instanceof Account) {
                                        employer = (Account) employerObject;
                                        employersToInsert.add(employer);
                                        employersByExternalId.put(
                                            maasik.MISPAR_MEZAHE_MAASIK,
                                            employer
                                        );
                                    } else if (
                                        employerObject instanceof Employer_to_Lead__c
                                    ) {
                                        Employer_to_Lead__c employerToLead = (Employer_to_Lead__c) employerObject;
                                        if (employerToLead != null) {
                                            employersToLeadInsert.add(
                                                employerToLead
                                            );
                                        }
                                    } else if (
                                        employerObject instanceof Employer_to_Life_Policy__c
                                    ) {
                                        Employer_to_Life_Policy__c employerToPolicy = (Employer_to_Life_Policy__c) employerObject;
                                        if (employerToPolicy != null) {
                                            employersToLifePoliciesInsert.add(
                                                employerToPolicy
                                            );
                                        }
                                    }
                                }
                            } else {
                                if (lifePolicy.Id == null) {
                                    List<SObject> employerToPolicyList = mislakaBuilder.handleEmployer(
                                        maasik,
                                        insured,
                                        lifePolicy,
                                        log,
                                        employer
                                    );
                                    if (!employerToPolicyList.isEmpty()) {
                                        if (
                                            employerToPolicyList[0] != null &&
                                            employerToPolicyList[0] instanceof Employer_to_Life_Policy__c
                                        ) {
                                            Employer_to_Life_Policy__c employerToPolicy = (Employer_to_Life_Policy__c) employerToPolicyList[0];
                                            employersToLifePoliciesInsert.add(
                                                employerToPolicy
                                            );
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if (policy.Tsua != null) {
                        Yield__c yield = mislakaBuilder.createYield(
                            policy.Tsua,
                            lifePolicy,
                            acc,
                            insured,
                            carrier,
                            log
                        );
                        if (yield != null) {
                            yieldToInsert.add(yield);
                        }
                    }

                    if (
                        policy.PerutMeyupeKoach != null &&
                        !policy.PerutMeyupeKoach.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutMeyupeKoach pm : policy.PerutMeyupeKoach
                        ) {
                            ProFin__Power_of_Attorney_Details__c powerOfAttorneyDetailsRecord = mislakaBuilder.createPowerOfAttorneyDetails(
                                pm,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (powerOfAttorneyDetailsRecord != null) {
                                powerOfAttorneyDetailsToInsert.add(
                                    powerOfAttorneyDetailsRecord
                                );
                            }
                        }
                    }

                    if (policy.Halvaa != null && !policy.Halvaa.isEmpty()) {
                        for (MislakaWrapper.Halvaa l : policy.Halvaa) {
                            Loan__c loan = mislakaBuilder.createLoan(
                                l,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (loan != null) {
                                loanToInsert.add(loan);
                            }
                        }
                    }

                    if (
                        policy.PirteyTvia != null &&
                        !policy.PirteyTvia.isEmpty()
                    ) {
                        for (MislakaWrapper.PirteyTvia c : policy.PirteyTvia) {
                            Claim__c claim = mislakaBuilder.createClaim(
                                c,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (claim != null) {
                                claimToInsert.add(claim);
                            }
                        }
                    }

                    if (
                        policy.PerutMitryot != null &&
                        !policy.PerutMitryot.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutMitryot perut : policy.PerutMitryot
                        ) {
                            Balance_Detail__c balancePerut = mislakaBuilder.createBalanceDetails(
                                perut,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (balancePerut != null) {
                                balanceDetailsToInsert.add(balancePerut);
                            }
                        }
                    }

                    if (
                        policy.NetuneiGvia != null &&
                        !policy.NetuneiGvia.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.NetuneiGvia gvia : policy.NetuneiGvia
                        ) {
                            Collection__c collection = mislakaBuilder.createCollection(
                                gvia,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (collection != null) {
                                collectionToInsert.add(collection);
                            }
                        }
                    }

                    if (
                        policy.PirteiHaasaka != null &&
                        !policy.PirteiHaasaka.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PirteiHaasaka employmentDetail : policy.PirteiHaasaka
                        ) {
                            Employment_Detail__c employmentDetailRecord = mislakaBuilder.createEmploymentDetail(
                                employmentDetail,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (employmentDetailRecord != null) {
                                employmentDetailToInsert.add(
                                    employmentDetailRecord
                                );
                            }
                        }
                    }

                    if (
                        policy.YitraLefiGilPrisha != null &&
                        !policy.YitraLefiGilPrisha.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.YitraLefiGilPrisha yitra : policy.YitraLefiGilPrisha
                        ) {
                            Retirement_Balance__c retirementBalance = mislakaBuilder.createRetirementBalance(
                                yitra,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (retirementBalance != null) {
                                RetirementBalanceToInsert.add(
                                    retirementBalance
                                );
                                if (
                                    yitra.kupa != null && !yitra.kupa.isEmpty()
                                ) {
                                    for (MislakaWrapper.Kupa k : yitra.kupa) {
                                        Kupa__c kupa = mislakaBuilder.createKupa(
                                            k,
                                            lifePolicy,
                                            acc,
                                            insured,
                                            carrier,
                                            log
                                        );
                                        if (kupa != null) {
                                            kupaToInsert.add(kupa);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if (
                        policy.PerutHafrashotLePolisa != null &&
                        !policy.PerutHafrashotLePolisa.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutHafrashotLePolisa hafrasha : policy.PerutHafrashotLePolisa
                        ) {
                            Deposit__c deposit = mislakaBuilder.createDeposit(
                                hafrasha,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (deposit != null) {
                                depositToInsert.add(deposit);
                            }
                        }
                    }

                    if (
                        policy.PerutMasluleiHashkaa != null &&
                        !policy.PerutMasluleiHashkaa.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutMasluleiHashkaa maslul : policy.PerutMasluleiHashkaa
                        ) {
                            Investment_Route__c investment = mislakaBuilder.createInvestment(
                                maslul,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (investment != null) {
                                investmentToInsert.add(investment);
                            }
                        }
                    }

                    if (
                        policy.PerutPirteiHafkadaAchrona != null &&
                        !policy.PerutPirteiHafkadaAchrona.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutPirteiHafkadaAchrona lastHafkada : policy.PerutPirteiHafkadaAchrona
                        ) {
                            Last_Deposit_Details__c lastDeposit = mislakaBuilder.createLastDepositDetails(
                                lastHafkada,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (lastDeposit != null) {
                                lastDepositDetailsToInsert.add(lastDeposit);
                                if (
                                    lastHafkada.PerutHafkadaAchrona != null &&
                                    !lastHafkada.PerutHafkadaAchrona.isEmpty()
                                ) {
                                    for (
                                        MislakaWrapper.PerutHafkadaAchrona detailsOfLastDeposit : lastHafkada.PerutHafkadaAchrona
                                    ) {
                                        Details_of_Last_Deposit__c detailsLastDeposit = mislakaBuilder.createDetailsLastDeposit(
                                            detailsOfLastDeposit,
                                            lifePolicy,
                                            acc,
                                            insured,
                                            carrier,
                                            log
                                        );
                                        if (detailsLastDeposit != null) {
                                            DetailsOflastDepositToInsert.add(
                                                detailsLastDeposit
                                            );
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if (
                        policy.PerutHafkadotMetchilatShana != null &&
                        !policy.PerutHafkadotMetchilatShana.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutHafkadotMetchilatShana startYearDeposit : policy.PerutHafkadotMetchilatShana
                        ) {
                            Deposit_Details_from_Start_of_Year__c startYearDepositRecord = mislakaBuilder.createStartYearDeposite(
                                startYearDeposit,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (startYearDepositRecord != null) {
                                depositDetailsFromStartOfYearToInsert.add(
                                    startYearDepositRecord
                                );
                            }
                        }
                    }

                    if (
                        policy.HafkadotShnatiyot != null &&
                        !policy.HafkadotShnatiyot.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.HafkadotShnatiyot annualyDeposit : policy.HafkadotShnatiyot
                        ) {
                            Annual_Deposits__c annualyDepositRecord = mislakaBuilder.createAnnualDeposit(
                                annualyDeposit,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (annualyDepositRecord != null) {
                                annualDepositsToInsert.add(
                                    annualyDepositRecord
                                );
                            }
                        }
                    }

                    if (
                        policy.MeshichaNiud != null &&
                        !policy.MeshichaNiud.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.MeshichaNiud meshicaNiud : policy.MeshichaNiud
                        ) {
                            Withdrawal_Transfer__c meshicaNiudRecord = mislakaBuilder.createWithdrawlTransfer(
                                meshicaNiud,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (meshicaNiudRecord != null) {
                                withdrawalTransferToInsert.add(
                                    meshicaNiudRecord
                                );
                            }
                        }
                    }

                    if (
                        policy.ChovPigur != null && !policy.ChovPigur.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.ChovPigur chovPigur : policy.ChovPigur
                        ) {
                            Arrears__c chovPigurRecord = mislakaBuilder.createArrears(
                                chovPigur,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (chovPigurRecord != null) {
                                arrearsToInsert.add(chovPigurRecord);
                            }
                        }
                    }

                    if (
                        policy.HotzaotBafoalLehodeshDivoach != null &&
                        !policy.HotzaotBafoalLehodeshDivoach.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.HotzaotBafoalLehodeshDivoach hotzaBafoal : policy.HotzaotBafoalLehodeshDivoach
                        ) {
                            Reported_Month_Actual_Expenses__c hotzaBafoalRecord = mislakaBuilder.createReportActualExpense(
                                hotzaBafoal,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (hotzaBafoalRecord != null) {
                                expenseToInsert.add(hotzaBafoalRecord);
                            }
                        }
                    }

                    if (
                        policy.PerutYitrotLesofShanaKodemet != null &&
                        !policy.PerutYitrotLesofShanaKodemet.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutYitrotLesofShanaKodemet perutLesofShana : policy.PerutYitrotLesofShanaKodemet
                        ) {
                            Balance_Details_for_End_of_Previous_Year__c perutLesofShanaRecord = mislakaBuilder.createPerutLesofShana(
                                perutLesofShana,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (perutLesofShanaRecord != null) {
                                balanceEndYearToInsert.add(
                                    perutLesofShanaRecord
                                );
                            }
                        }
                    }

                    if (
                        policy.PerutYitrot != null &&
                        !policy.PerutYitrot.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutYitrot yitra : policy.PerutYitrot
                        ) {
                            Balance__c balance = mislakaBuilder.createBalance(
                                yitra,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (balance != null) {
                                balanceToInsert.add(balance);
                            }
                        }
                    }

                    if (
                        policy.PerutMivneDmeiNihul != null &&
                        !policy.PerutMivneDmeiNihul.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutMivneDmeiNihul mv : policy.PerutMivneDmeiNihul
                        ) {
                            Management_Fee__c managment = mislakaBuilder.createManagment(
                                mv,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (managment != null) {
                                managmentFeeToInsert.add(managment);
                            }
                        }
                    }

                    if (
                        policy.PerutYitraLeTkufa != null &&
                        !policy.PerutYitraLeTkufa.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.PerutYitraLeTkufa periodBalance : policy.PerutYitraLeTkufa
                        ) {
                            Period_Balance_Details__c periodBalanceRecord = mislakaBuilder.createPeriodBalance(
                                periodBalance,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (periodBalanceRecord != null) {
                                periodBalanceToInsert.add(periodBalanceRecord);
                            }
                        }
                    }

                    if (
                        policy.NesilutTag != null &&
                        !policy.NesilutTag.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.NesilutTag liquidityBenfit : policy.NesilutTag
                        ) {
                            Liquidity_and_Benefit__c liquidityBenfitRecord = mislakaBuilder.createliquidityBenfit(
                                liquidityBenfit,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (liquidityBenfitRecord != null) {
                                liquidityBenefitBalanceToInsert.add(
                                    liquidityBenfitRecord
                                );
                            }
                        }
                    }

                    if (
                        policy.YitrotShonot != null &&
                        !policy.YitrotShonot.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.YitrotShonot otherBalance : policy.YitrotShonot
                        ) {
                            Other_Balances__c otherBalanceRecord = mislakaBuilder.createOtherBalance(
                                otherBalance,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log
                            );
                            if (otherBalanceRecord != null) {
                                otherBalancesToInsert.add(otherBalanceRecord);
                            }
                        }
                    }

                    if (policy.Kisuim != null && !policy.Kisuim.isEmpty()) {
                        for (MislakaWrapper.Kisui c : policy.Kisuim) {
                            Policy_Coverage__c cover = mislakaBuilder.createCover(
                                c,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                log,
                                'Insurance Company'
                            );
                            if (cover != null) {
                                coversToInsert.add(cover);
                            }
                            if (c.Mutav != null && c.Mutav.isEmpty()) {
                                for (MislakaWrapper.Mutav mutav : c.Mutav) {
                                    List<SObject> insuredList = new List<SObject>();
                                    Contact contactInsuredOnPolicy = (insuredOnPoliciesByExternalId.get(
                                            mutav.MISPAR_ZIHUY_MUTAV
                                        ) != null)
                                        ? insuredOnPoliciesByExternalId.get(
                                              mutav.MISPAR_ZIHUY_MUTAV
                                          )
                                        : contactsByExternalId.get(
                                              mutav.MISPAR_ZIHUY_MUTAV
                                          );

                                    if (contactInsuredOnPolicy == null) {
                                        if (
                                            contactIds.contains(
                                                mutav.MISPAR_ZIHUY_MUTAV
                                            )
                                        ) {
                                            insuredList = mislakaBuilder.handleInsuredPersonOnPolicy(
                                                mutav,
                                                lifePolicy,
                                                acc,
                                                insured,
                                                log
                                            );
                                        } else {
                                            insuredList = mislakaBuilder.handleInsuredPersonOnPolicy(
                                                mutav,
                                                lifePolicy,
                                                acc,
                                                null,
                                                log
                                            );
                                        }
                                    } else {
                                        insuredList = mislakaBuilder.handleInsuredPersonOnPolicy(
                                            mutav,
                                            lifePolicy,
                                            acc,
                                            contactInsuredOnPolicy,
                                            log
                                        );
                                    }

                                    for (SObject insuredObject : insuredList) {
                                        if (insuredObject instanceof Contact) {
                                            Contact insuredOnPolicyContact = (Contact) insuredObject;
                                            if (insuredOnPolicyContact != null)
                                                contactsToInsert.add(
                                                    insuredOnPolicyContact
                                                );
                                        } else if (
                                            insuredObject instanceof Insured_Person_on_Policy__c
                                        ) {
                                            Insured_Person_on_Policy__c insuredOnPolicy = (Insured_Person_on_Policy__c) insuredObject;
                                            if (insuredOnPolicy != null)
                                                insuredPersonOnPoliciesToInsert.add(
                                                    insuredOnPolicy
                                                );
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Input_From_External_System__c input = Builder.createInput(
                        loadId,
                        lifePolicy,
                        acc,
                        insured,
                        carrier
                    );
                    if (input != null) {
                        inputsToInsert.add(input);
                    }
                    if (String.isNotBlank(lifePolicy.Id)) {
                        stagingRecord.Policy_Number__c = lifePolicy.Policy_Number__c;
                        stagingRecord.Life_Policy__c = lifePolicy.Id;
                    } else {
                        stagingRecord.Policy_Number__c = '';
                        stagingRecord.Life_Policy__r = new Life_Policy__c(
                            Batch_External_ID__c = lifePolicy.Batch_External_ID__c
                        );
                    }
                    stagingRecordsToUpdate.add(stagingRecord);
                } catch (Exception ex) {
                    system.Debug(trim255(ex.getMessage()));
                    stagingRecord.Status__c = 'Failed';
                    stagingRecord.Error_Message__c = trim255(ex.getMessage());
                    stagingRecord.Retry_Count__c = (stagingRecord.Retry_Count__c ==
                        null
                        ? 1
                        : stagingRecord.Retry_Count__c + 1);
                    stagingRecordsToUpdate.add(stagingRecord);
                }
            }

            if (!chiledObjectToDelete.isEmpty()) {
                handleDelete(chiledObjectToDelete);
            }
            if (!accountsToInsert.isEmpty()) {
                handleUpsertByExternalId(
                    accountsToInsert,
                    Account.Batch_External_ID__c,
                    'Accounts'
                );
            }
            if (!contactsToInsert.isEmpty()) {
                handleUpsertByExternalId(
                    contactsToInsert,
                    Contact.Batch_External_ID__c,
                    'Contacts'
                );
                // Database.upsert sets .Id on records that succeeded in-place.
                // Contacts that still have null Id failed (validation rule, etc.).
                // Remove their policies from policiesToInsert before policy DML
                // to prevent cascading "Foreign key external ID not found" errors.
                Set<String> failedContactExtIds = new Set<String>();
                for (Contact con : contactsToInsert) {
                    if (con.Id == null && String.isNotBlank(con.Batch_External_ID__c)) {
                        failedContactExtIds.add(con.Batch_External_ID__c);
                    }
                }
                if (!failedContactExtIds.isEmpty()) {
                    List<Life_Policy__c> kept = new List<Life_Policy__c>();
                    for (Life_Policy__c pol : policiesToInsert) {
                        String insuredExtId = (pol.Insured_Person__r != null)
                            ? pol.Insured_Person__r.Batch_External_ID__c
                            : null;
                        if (insuredExtId != null &&
                            failedContactExtIds.contains(insuredExtId)) {
                            Input_From_External_System__c err =
                                new Input_From_External_System__c();
                            err.Load_Identifier_Lookup__c = loadId;
                            err.Failed__c = true;
                            err.Error__c =
                                'Skipped policy: Contact ' + insuredExtId +
                                ' failed to insert (validation rule or duplicate)';
                            if (pol.Policy_Number__c != null) {
                                err.Policy_Number__c = pol.Policy_Number__c;
                            }
                            inputsToInsert.add(err);
                        } else {
                            kept.add(pol);
                        }
                    }
                    policiesToInsert = kept;
                }
            }
            if (!employersToInsert.isEmpty()) {
                // Phase C race: multiple parallel batch instances (one per
                // Lambda chunk) can independently synthesize the same Employer
                // Account from the same MISPAR_ZIHUY_LAKOACH_MAASIK and race
                // to insert. Empirically observed on 2026-05-21: 18/18
                // failures on Clal Life .exe came from this path (not the
                // Household/Insured upsert, which already uses upsert-by-
                // external-id). Route through the shared helper so the
                // retry-on-DUPLICATE_VALUE logic applies here too.
                handleUpsertByExternalId(
                    employersToInsert,
                    Account.Batch_External_ID__c,
                    'Employers'
                );
            }
            if (!policiesToInsert.isEmpty()) {
                // Same race surface as Employers above — two batches can both
                // see Phase B return null for the same policy number and
                // attempt parallel inserts. Life_Policy.Batch_External_ID__c
                // is the unique constraint.
                handleUpsertByExternalId(
                    policiesToInsert,
                    Life_Policy__c.Batch_External_ID__c,
                    'Life Policies'
                );
            }
            if (!policiesToUpdate.isEmpty()) {
                handleUpdate(policiesToUpdate, 'Life Policies');
            }
            if (!employersToLeadInsert.isEmpty()) {
                handleInsert(employersToLeadInsert, 'Employers To Leads');
            }
            if (!employersToLifePoliciesInsert.isEmpty()) {
                handleInsert(
                    employersToLifePoliciesInsert,
                    'Employers To Life Policies'
                );
            }

            if (!coversToInsert.isEmpty()) {
                handleInsert(coversToInsert, 'Policy Coverages');
            }

            if (!insuredPersonOnPoliciesToInsert.isEmpty()) {
                handleInsert(
                    insuredPersonOnPoliciesToInsert,
                    'Insured Person On Policies'
                );
            }

            if (!yieldToInsert.isEmpty()) {
                handleInsert(yieldToInsert, 'Yields');
            }

            if (!loanToInsert.isEmpty()) {
                handleInsert(loanToInsert, 'Loans');
            }

            if (!powerOfAttorneyDetailsToInsert.isEmpty()) {
                handleInsert(
                    powerOfAttorneyDetailsToInsert,
                    'Power Of Attorney Details'
                );
            }

            if (!claimToInsert.isEmpty()) {
                handleInsert(claimToInsert, 'Claims');
            }

            if (!balanceDetailsToInsert.isEmpty()) {
                handleInsert(balanceDetailsToInsert, 'Balance Details');
            }
            if (!collectionToInsert.isEmpty()) {
                handleInsert(collectionToInsert, 'Collections');
            }
            if (!employmentDetailToInsert.isEmpty()) {
                handleInsert(employmentDetailToInsert, 'employment Detail');
            }
            if (!RetirementBalanceToInsert.isEmpty()) {
                handleInsert(RetirementBalanceToInsert, 'Retirement Balance');
            }
            if (!kupaToInsert.isEmpty()) {
                handleInsert(kupaToInsert, 'Kupas');
            }
            if (!depositToInsert.isEmpty()) {
                handleInsert(depositToInsert, 'Deposits');
            }
            if (!investmentToInsert.isEmpty()) {
                handleInsert(investmentToInsert, 'Investment Route');
            }
            if (!lastDepositDetailsToInsert.isEmpty()) {
                handleInsert(
                    lastDepositDetailsToInsert,
                    'Last Deposit Details'
                );
            }
            if (!DetailsOflastDepositToInsert.isEmpty()) {
                handleInsert(
                    DetailsOflastDepositToInsert,
                    'Details of Last Deposit'
                );
            }
            if (!depositDetailsFromStartOfYearToInsert.isEmpty()) {
                handleInsert(
                    depositDetailsFromStartOfYearToInsert,
                    'Deposit Details from Start of Year'
                );
            }
            if (!annualDepositsToInsert.isEmpty()) {
                handleInsert(annualDepositsToInsert, 'Annual Deposits');
            }
            if (!withdrawalTransferToInsert.isEmpty()) {
                handleInsert(withdrawalTransferToInsert, 'Withdrawal Transfer');
            }
            if (!arrearsToInsert.isEmpty()) {
                handleInsert(arrearsToInsert, 'Arrears');
            }
            if (!expenseToInsert.isEmpty()) {
                handleInsert(expenseToInsert, 'Reported Month Actual Expenses');
            }
            if (!balanceEndYearToInsert.isEmpty()) {
                handleInsert(
                    balanceEndYearToInsert,
                    'Balance Details for End of Previous Year'
                );
            }
            if (!managmentFeeToInsert.isEmpty()) {
                handleInsert(managmentFeeToInsert, 'Management Fees');
            }
            if (!balanceToInsert.isEmpty()) {
                handleInsert(balanceToInsert, 'Balances');
            }
            if (!periodBalanceToInsert.isEmpty()) {
                handleInsert(periodBalanceToInsert, 'Period Balance Details');
            }
            if (!liquidityBenefitBalanceToInsert.isEmpty()) {
                handleInsert(
                    liquidityBenefitBalanceToInsert,
                    'Liquidity and Benefit'
                );
            }
            if (!otherBalancesToInsert.isEmpty()) {
                handleInsert(otherBalancesToInsert, 'Other Balances');
            }
            if (!stagingRecordsToUpdate.isEmpty()) {
                handleUpdate(stagingRecordsToUpdate, 'Staging Records');
            }
            if (!inputsToInsert.isEmpty()) {
                handleInsert(inputsToInsert, 'External Inputs');
            }
            markStagingComplete(scope);
        } catch (Exception e) {
            // Persist the failure to the Load_Identifier__c so a handleNotMain
            // failure surfaces in record views / SOQL instead of the record
            // sitting in 'Processing' forever (markStagingComplete never ran
            // and no LI status transition occurred). This is the same pattern
            // applied to finish()'s outer catch in commit c130230a (see the
            // May 2026 incident handoff).
            String detail =
                'handleNotMain failure for Load_Identifier ' +
                log.Id +
                ' | type=' +
                e.getTypeName() +
                ' | msg=' +
                e.getMessage() +
                ' | stack=' +
                e.getStackTraceString();
            if (detail != null && detail.length() > 131000) {
                detail = detail.left(131000);
            }
            System.debug(LoggingLevel.ERROR, detail);

            try {
                Load_Identifier__c failed = new Load_Identifier__c(
                    Id = log.Id,
                    Load_Status__c = 'Failed',
                    Event_File_Content__c = detail
                );
                update failed;
            } catch (Exception nested) {
                System.debug(
                    LoggingLevel.ERROR,
                    'Failed to mark Load_Identifier failed: ' +
                    nested.getMessage()
                );
            }

            try {
                pub.publishNotification(
                    'שגיאה בקליטת פרודוקציה: ' + trim255(e.getMessage()),
                    log.Id,
                    null,
                    null
                );
            } catch (Exception notifyEx) {
                System.debug(
                    LoggingLevel.ERROR,
                    'handleNotMain publishNotification failed (Load_Identifier ' +
                        log.Id +
                        ' was already persisted as Failed): ' +
                        notifyEx.getMessage()
                );
            }
        }
    }

    private void handleMain(
        SObject[] scope,
        Load_Identifier__c log,
        Account carrier
    ) {
        if (carrier == null) {
            throw new IllegalArgumentException(
                'לא ניתן לעבד פוליסות חיים ללא חברת ביטוח. יש לבחור חברת ביטוח ולהעלות את הקובץ מחדש.'
            );
        }

        Set<String> accountIds = new Set<String>();
        Set<String> contactIds = new Set<String>();
        Set<String> policyIds = new Set<String>();
        Set<String> agentIds = new Set<String>();

        // Phase A: Collection
        for (SObject s : scope) {
            Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload policy = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stagingRecord.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );
            policy.normalizeIds();

            // 1. Account IDs (Household) - Prefer Customer, fallback to Main Insured
            if (
                policy.YeshutLakoach != null &&
                isUsableId(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH)
            ) {
                addWithRaw(accountIds, policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH);
            } else if (
                policy.YeshutMevutach != null &&
                isUsableId(policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
            ) {
                addWithRaw(accountIds, policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH);
            }

            // 2. Contact IDs - Main Insured
            if (
                policy.YeshutMevutach != null &&
                isUsableId(policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
            ) {
                addWithRaw(contactIds, policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH);
            }

            // 3. Contact IDs - Secondary Insured (from _SECONDARY fields on YeshutMevutach)
            if (
                policy.YeshutMevutach != null &&
                isUsableId(policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY)
            ) {
                addWithRaw(
                    contactIds,
                    policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY
                );
            }

            // 4. Contact IDs - Coverage Insureds (Spouse, Children, etc.)
            if (policy.Kisuim != null) {
                for (ProdukziaWrapper.Kisui kisui : policy.Kisuim) {
                    if (
                        kisui.YeshutMevutach != null &&
                        isUsableId(kisui.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
                    ) {
                        addWithRaw(
                            contactIds,
                            kisui.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                        );
                    }
                }
            }

            // 4. Policy IDs
            if (isUsableId(policy.MISPAR_POLISA_NAKI)) {
                policyIds.add(policy.MISPAR_POLISA_NAKI);
            }

            // 5. Agent IDs
            if (isUsableId(policy.MPR_MEFITZ_BE_YATZRAN)) {
                try {
                    agentIds.add(policy.MPR_MEFITZ_BE_YATZRAN);
                } catch (Exception e) {
                    System.debug(
                        'Skipping invalid decimal: ' +
                        policy.MPR_MEFITZ_BE_YATZRAN
                    );
                }
            }
        }

        // Phase B: Database Preparation (Read)
        Map<String, Agent_Number__c> existingAgents = new Map<String, Agent_Number__c>(
            [
                SELECT
                    Id,
                    Agent_Number_in_the_Insure__c,
                    Contact_Person_Joint_Agent_Name__c
                FROM Agent_Number__c
                WHERE Agent_Number_in_the_Insure__c IN :agentIds
            ]
        );

        Map<String, Agent_Number__c> agentsByAgentNumber = new Map<String, Agent_Number__c>();
        for (Agent_Number__c agent : existingAgents.values()) {
            agentsByAgentNumber.put(
                String.valueOf(agent.Agent_Number_in_the_Insure__c),
                agent
            );
        }

        Map<String, Account> existingAccounts = new Map<String, Account>(
            [
                SELECT Id, Batch_External_ID__c, National_ID__c
                FROM Account
                WHERE
                    Batch_External_ID__c IN :accountIds
                    OR National_ID__c IN :accountIds
            ]
        );

        Map<String, Account> accountsByExternalId = new Map<String, Account>();
        for (Account acc : existingAccounts.values()) {
            putAccountByKey(accountsByExternalId, acc);
        }

        Map<String, Contact> existingContacts = new Map<String, Contact>(
            [
                SELECT Id, Batch_External_ID__c, National_ID__c
                FROM Contact
                WHERE
                    Batch_External_ID__c IN :contactIds
                    OR National_ID__c IN :contactIds
            ]
        );

        Map<String, Contact> contactsByExternalId = new Map<String, Contact>();
        for (Contact con : existingContacts.values()) {
            putContactByKey(contactsByExternalId, con);
        }

        Map<String, Life_Policy__c> existingPolicies = new Map<String, Life_Policy__c>(
            [
                SELECT
                    Id,
                    Batch_External_ID__c,
                    Policy_Number__c,
                    Policy_Number_Normalized__c,
                    Household__c,
                    Household__r.National_ID__c,
                    Insured_Person__c,
                    Insured_Person__r.National_ID__c,
                    Secondary_Insured__c
                FROM Life_Policy__c
                WHERE
                    Carrier__c = :carrier.Id
                    AND (Batch_External_ID__c IN :policyIds
                    OR Policy_Number__c IN :policyIds
                    OR Policy_Number_Normalized__c IN :policyIds)
            ]
        );

        Map<String, Life_Policy__c> policiesByExternalId = new Map<String, Life_Policy__c>();
        for (Life_Policy__c pol : existingPolicies.values()) {
            if (pol.Batch_External_ID__c != null) {
                policiesByExternalId.put(pol.Batch_External_ID__c, pol);
            } else if (pol.Policy_Number_Normalized__c != null) {
                policiesByExternalId.put(pol.Policy_Number_Normalized__c, pol);
            } else if (pol.Policy_Number__c != null) {
                policiesByExternalId.put(pol.Policy_Number__c, pol);
            }
        }

        List<SObject> chiledObjectToDelete = new List<SObject>();
        List<Account> accountsToInsert = new List<Account>();
        List<Contact> contactsToInsert = new List<Contact>();
        List<Life_Policy__c> policiesToInsert = new List<Life_Policy__c>();
        List<Life_Policy__c> policiesToUpdate = new List<Life_Policy__c>();
        List<Policy_Coverage__c> coversToInsert = new List<Policy_Coverage__c>();
        List<Insured_Person_on_Policy__c> insuredPersonOnPoliciesToInsert = new List<Insured_Person_on_Policy__c>();
        List<Input_From_External_System__c> inputsToInsert = new List<Input_From_External_System__c>();

        // Local maps to prevent duplicate creation within the same batch
        Map<String, Account> newAccountsMap = new Map<String, Account>();
        Map<String, Contact> newContactsMap = new Map<String, Contact>();
        // Key = policyNumber__nationalId (composite). Bare policy number alone
        // is NOT a duplicate signal — same number can exist for different customers.
        Map<String, Life_Policy__c> newPoliciesMap = new Map<String, Life_Policy__c>();

        // Phase C: Entity Processing (Loop 1 - Accounts & Contacts)
        for (SObject s : scope) {
            Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload policy = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stagingRecord.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );
            // Phase A normalizes a throwaway copy; this loop re-deserializes a
            // fresh one, so without re-normalizing here the Contacts/Accounts get
            // created with the raw national-id (e.g. 8-digit, leading zero
            // dropped). That fails the Contact `National_ID_Must_Be_9_Digits`
            // validation rule, the Contact is never inserted, and every child
            // record referencing it by Batch_External_ID__c fails with
            // "Foreign key external ID ... not found". Re-normalize so the
            // created records match the keys Phase A collected and Phase D uses.
            policy.normalizeIds();

            // 1. Resolve Household (Account)
            ProdukziaWrapper.YeshutLakoach lakoach = policy.YeshutLakoach;
            String householdId = null;

            // Fallback logic for Household
            if (
                lakoach == null || String.isBlank(lakoach.MISPAR_ZIHUY_LAKOACH)
            ) {
                if (policy.YeshutMevutach != null) {
                    lakoach = new ProdukziaWrapper.YeshutLakoach();
                    lakoach.MISPAR_ZIHUY_LAKOACH = policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH;
                    lakoach.SHEM_PRATI = policy.YeshutMevutach.SHEM_PRATI;
                    lakoach.SHEM_MISHPACHA = policy.YeshutMevutach.SHEM_MISHPACHA;
                }
            }

            if (
                lakoach != null &&
                String.isNotBlank(lakoach.MISPAR_ZIHUY_LAKOACH)
            ) {
                householdId = lakoach.MISPAR_ZIHUY_LAKOACH;
                Account acc = accountsByExternalId.get(householdId);

                // Check if already created in this batch
                if (acc == null) {
                    acc = newAccountsMap.get(householdId);
                }

                if (acc == null) {
                    acc = builder.createAccount(
                        lakoach,
                        log.Selected_Owner__c,
                        log.Selected_Profit_Center__c
                    );
                    if (acc != null) {
                        accountsToInsert.add(acc);
                        newAccountsMap.put(householdId, acc);
                    }
                }
            }

            // 2. Resolve ALL Contacts (Main + Coverages)
            // Helper set to avoid processing same contact twice for this policy
            Set<String> processedContactIds = new Set<String>();

            // Main Insured
            if (
                policy.YeshutMevutach != null &&
                String.isNotBlank(policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
            ) {
                processedContactIds.add(
                    policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                );
            }

            // Secondary Insured (from _SECONDARY fields)
            if (
                policy.YeshutMevutach != null &&
                String.isNotBlank(
                    policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY
                )
            ) {
                processedContactIds.add(
                    policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY
                );
            }

            // Coverage Insureds
            if (policy.Kisuim != null) {
                for (ProdukziaWrapper.Kisui kisui : policy.Kisuim) {
                    if (
                        kisui.YeshutMevutach != null &&
                        String.isNotBlank(
                            kisui.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                        )
                    ) {
                        processedContactIds.add(
                            kisui.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                        );
                    }
                }
            }

            // Create Contacts
            for (String cid : processedContactIds) {
                Contact existingCon = contactsByExternalId.get(cid);

                // Check if already created in this batch
                if (existingCon == null) {
                    existingCon = newContactsMap.get(cid);
                }

                if (existingCon == null) {
                    // We need the data source for this contact.
                    // It could be the Main Insured or a Coverage Insured.
                    ProdukziaWrapper.YeshutMevutach sourceMevutach = null;

                    if (
                        policy.YeshutMevutach != null &&
                        policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH == cid
                    ) {
                        sourceMevutach = policy.YeshutMevutach;
                    } else if (
                        policy.YeshutMevutach != null &&
                        policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY ==
                        cid
                    ) {
                        // Build synthetic YeshutMevutach from _SECONDARY fields
                        sourceMevutach = new ProdukziaWrapper.YeshutMevutach();
                        sourceMevutach.MISPAR_ZIHUY_LAKOACH = policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY;
                        sourceMevutach.SHEM_PRATI = policy.YeshutMevutach.SHEM_PRATI_SECONDARY;
                        sourceMevutach.SHEM_MISHPACHA = policy.YeshutMevutach.SHEM_MISHPACHA;
                        sourceMevutach.TAARICH_LEYDA = policy.YeshutMevutach.TAARICH_LEYDA_SECONDARY;
                        sourceMevutach.MIN = policy.YeshutMevutach.MIN_SECONDARY;
                    } else if (policy.Kisuim != null) {
                        for (ProdukziaWrapper.Kisui kisui : policy.Kisuim) {
                            if (
                                kisui.YeshutMevutach != null &&
                                kisui.YeshutMevutach.MISPAR_ZIHUY_LAKOACH == cid
                            ) {
                                sourceMevutach = kisui.YeshutMevutach;
                                break;
                            }
                        }
                    }

                    if (sourceMevutach != null) {
                        // Create Contact linked to the Household
                        Account householdRef = new Account(
                            Batch_External_ID__c = householdId
                        );
                        // We pass a dummy account with external ID so builder can link it
                        Contact newCon = builder.createContact(
                            sourceMevutach,
                            householdRef, // Link to household
                            log.Selected_Owner__c,
                            log.Selected_Profit_Center__c,
                            log.Selected_Sell_Rep__c
                        );
                        if (newCon != null) {
                            contactsToInsert.add(newCon);
                            newContactsMap.put(cid, newCon);
                        }
                    }
                }
            }
        }

        // Execute DML for Accounts and Contacts
        if (!accountsToInsert.isEmpty()) {
            handleUpsertByExternalId(
                accountsToInsert,
                Account.Batch_External_ID__c,
                'Accounts'
            );
        }
        if (!contactsToInsert.isEmpty()) {
            handleUpsertByExternalId(
                contactsToInsert,
                Contact.Batch_External_ID__c,
                'Contacts'
            );
        }

        // Refresh Maps after Insert
        // We re-query to get the Ids of the newly created records
        existingAccounts = new Map<String, Account>(
            [
                SELECT Id, Batch_External_ID__c, National_ID__c
                FROM Account
                WHERE
                    Batch_External_ID__c IN :accountIds
                    OR National_ID__c IN :accountIds
            ]
        );
        for (Account acc : existingAccounts.values()) {
            putAccountByKey(accountsByExternalId, acc);
        }

        existingContacts = new Map<String, Contact>(
            [
                SELECT Id, Batch_External_ID__c, National_ID__c
                FROM Contact
                WHERE
                    Batch_External_ID__c IN :contactIds
                    OR National_ID__c IN :contactIds
            ]
        );
        for (Contact con : existingContacts.values()) {
            putContactByKey(contactsByExternalId, con);
        }

        // Phase D: Policy & Coverage Processing (Loop 2)
        for (SObject s : scope) {
            Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload policy = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stagingRecord.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );
            // Match Phase A/C normalization so the contact/policy external-id
            // lookups in this loop resolve against the canonical 9-digit ids.
            policy.normalizeIds();

            // 1. Get Main Entities
            String householdId = (policy.YeshutLakoach != null &&
                String.isNotBlank(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH))
                ? policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                : (policy.YeshutMevutach != null
                      ? policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                      : null);

            String mainInsuredId = (policy.YeshutMevutach != null)
                ? policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                : null;

            Account acc = (householdId != null)
                ? accountsByExternalId.get(householdId)
                : null;
            Contact mainInsured = (mainInsuredId != null)
                ? contactsByExternalId.get(mainInsuredId)
                : null;

            // Critical Check: If Account or Main Insured are missing, we cannot process the policy safely
            if (acc == null || mainInsured == null) {
                Input_From_External_System__c errorInput = new Input_From_External_System__c();
                errorInput.Load_Identifier_Lookup__c = loadId;
                errorInput.Failed__c = true;
                errorInput.Error__c =
                    'Skipped Policy Processing: Missing Household (Account) or Main Insured (Contact). ' +
                    'HouseholdId: ' +
                    householdId +
                    ', MainInsuredId: ' +
                    mainInsuredId;
                if (policy.MISPAR_POLISA_NAKI != null) {
                    errorInput.Policy_Number__c = policy.MISPAR_POLISA_NAKI;
                }
                inputsToInsert.add(errorInput);
                continue; // Skip to next policy
            }

            // 2. Determine Secondary Insured (Policy Level)
            // Rule: Only if SUG_MEVUTACH == '2' (Spouse) AND valid YeshutMevutach exists on coverage
            Contact secondaryInsured = null;
            if (policy.Kisuim != null) {
                for (ProdukziaWrapper.Kisui kisui : policy.Kisuim) {
                    if (
                        kisui.SUG_MEVUTACH == '2' &&
                        kisui.YeshutMevutach != null &&
                        String.isNotBlank(
                            kisui.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                        )
                    ) {
                        secondaryInsured = contactsByExternalId.get(
                            kisui.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                        );
                        if (secondaryInsured != null) {
                            break; // Found the spouse, stop searching
                        }
                    }
                }
            }

            // 3. Create/Update Policy.
            // PFS-400: look up by customer-namespaced key FIRST so that
            // divergent records from earlier batches (created under
            // 'NAKI__nationalId') reconcile correctly on reimport. Falls
            // back to the bare MISPAR_POLISA_NAKI key for legacy records.
            String policyKey = String.isNotBlank(householdId)
                ? policy.MISPAR_POLISA_NAKI + '__' + householdId
                : policy.MISPAR_POLISA_NAKI;
            Life_Policy__c policyRecord = policiesByExternalId.get(policyKey);
            if (policyRecord == null) {
                policyRecord = policiesByExternalId.get(
                    policy.MISPAR_POLISA_NAKI
                );
            }

            // PFS-400: confirm the matched policy belongs to this row's
            // customer before treating it as an update.
            pfs400TotalRows++;
            Boolean pfs400Divergence = false;
            if (policyRecord != null) {
                Boolean belongsToThisRow = lifePolicyBelongsToCustomer(
                    policyRecord,
                    acc,
                    householdId
                );
                if (!belongsToThisRow) {
                    Boolean isOrphan = (policyRecord.Household__c == null &&
                    policyRecord.Insured_Person__c == null);
                    String entry;
                    if (isOrphan) {
                        entry =
                            'Policy ' +
                            policy.MISPAR_POLISA_NAKI +
                            ': creating new record alongside orphan ' +
                            policyRecord.Id +
                            ' under Household ' +
                            acc.Id;
                    } else {
                        entry =
                            'Policy ' +
                            policy.MISPAR_POLISA_NAKI +
                            ': existing record ' +
                            policyRecord.Id +
                            ' belongs to Household ' +
                            policyRecord.Household__c +
                            '; creating new record under Household ' +
                            acc.Id;
                    }
                    pfs400CollisionLog.add(entry);
                    pfs400DivergenceRows++;
                    policyRecord = null; // force INSERT branch
                    pfs400Divergence = true;
                }
            }

            // Intra-batch dedup: composite key (policy + customer) must both
            // match to be a true duplicate. Same policy number alone is not
            // sufficient — it can legitimately exist for different customers.
            if (policyRecord == null && newPoliciesMap.containsKey(policyKey)) {
                // Already created this exact policy in this chunk — skip.
                continue;
            }

            if (policyRecord == null) {
                policyRecord = builder.createPolicy(
                    policy,
                    acc,
                    mainInsured,
                    null,
                    carrier,
                    agentsByAgentNumber,
                    log.Selected_Owner__c,
                    log.Selected_Profit_Center__c,
                    log.Selected_Sell_Rep__c
                );
                // Always namespace the external ID by policy+customer so
                // the same policy number for different insureds stays unique.
                if (policyRecord != null && String.isNotBlank(householdId)) {
                    policyRecord.Batch_External_ID__c = policyKey;
                }
                // Explicitly set Secondary Insured
                if (secondaryInsured != null) {
                    policyRecord.Secondary_Insured__c = secondaryInsured.Id;
                }
                if (policyRecord != null) {
                    newPoliciesMap.put(policyKey, policyRecord);
                    policiesToInsert.add(policyRecord);
                }
            } else {
                // PFS-400: preserve a namespaced Batch_External_ID__c across
                // the UPDATE. PratBuilder.createPolicy unconditionally rewrites
                // this field from MISPAR_POLISA_NAKI, which would overwrite
                // our customer-namespaced key and trigger the unique
                // constraint against the original owner's record.
                String preservedExternalId = policyRecord.Batch_External_ID__c;
                policyRecord = builder.createPolicy(
                    policy,
                    acc,
                    mainInsured,
                    policyRecord,
                    carrier,
                    agentsByAgentNumber,
                    log.Selected_Owner__c,
                    log.Selected_Profit_Center__c,
                    log.Selected_Sell_Rep__c
                );
                if (policyRecord != null) {
                    if (
                        String.isNotBlank(preservedExternalId) &&
                        preservedExternalId.contains('__')
                    ) {
                        // already namespaced — preserve as-is
                        policyRecord.Batch_External_ID__c = preservedExternalId;
                    } else if (String.isNotBlank(householdId)) {
                        // migrate bare key to policy+customer namespace
                        policyRecord.Batch_External_ID__c =
                            policy.MISPAR_POLISA_NAKI +
                            '__' +
                            householdId;
                    }
                }
                // Explicitly set Secondary Insured
                if (secondaryInsured != null) {
                    policyRecord.Secondary_Insured__c = secondaryInsured.Id;
                }
                if (policyRecord != null) {
                    policiesToUpdate.add(policyRecord);
                }
                chiledObjectToDelete.addAll(
                    builder.deleteRelatedPolicyChildren(policyRecord.Id)
                );
            }

            // 4. Process Coverages
            if (policy.Kisuim != null && !policy.Kisuim.isEmpty()) {
                for (ProdukziaWrapper.Kisui c : policy.Kisuim) {
                    // Determine Coverage Contact
                    Contact coverageContact = mainInsured; // Default to Main Insured

                    if (
                        c.YeshutMevutach != null &&
                        String.isNotBlank(c.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
                    ) {
                        Contact specificInsured = contactsByExternalId.get(
                            c.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                        );
                        if (specificInsured != null) {
                            coverageContact = specificInsured;
                        }
                    }

                    Policy_Coverage__c cover = builder.createCover(
                        c,
                        policyRecord, // Will be linked via reference or external ID if new
                        acc,
                        coverageContact,
                        carrier,
                        log.Selected_Owner__c
                    );
                    if (cover != null) {
                        coversToInsert.add(cover);
                    }
                }
            }

            // 5. Create Insured_Person_on_Policy__c for all unique contacts on this policy
            Set<String> policyContactIds = new Set<String>();

            // Main Insured
            if (mainInsured != null) {
                String mainKey = String.isNotBlank(mainInsured.Id)
                    ? mainInsured.Id
                    : mainInsured.Batch_External_ID__c;
                if (
                    String.isNotBlank(mainKey) && policyContactIds.add(mainKey)
                ) {
                    insuredPersonOnPoliciesToInsert.add(
                        builder.createInsuredPersonOnPolicy(
                            policyRecord,
                            mainInsured
                        )
                    );
                }
            }

            // Secondary Insured
            if (secondaryInsured != null) {
                String secKey = String.isNotBlank(secondaryInsured.Id)
                    ? secondaryInsured.Id
                    : secondaryInsured.Batch_External_ID__c;
                if (String.isNotBlank(secKey) && policyContactIds.add(secKey)) {
                    insuredPersonOnPoliciesToInsert.add(
                        builder.createInsuredPersonOnPolicy(
                            policyRecord,
                            secondaryInsured
                        )
                    );
                }
            }

            // Coverage-level Insureds
            if (policy.Kisuim != null) {
                for (ProdukziaWrapper.Kisui c : policy.Kisuim) {
                    if (
                        c.YeshutMevutach != null &&
                        String.isNotBlank(c.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
                    ) {
                        Contact covContact = contactsByExternalId.get(
                            c.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                        );
                        if (covContact != null) {
                            String covKey = String.isNotBlank(covContact.Id)
                                ? covContact.Id
                                : covContact.Batch_External_ID__c;
                            if (
                                String.isNotBlank(covKey) &&
                                policyContactIds.add(covKey)
                            ) {
                                insuredPersonOnPoliciesToInsert.add(
                                    builder.createInsuredPersonOnPolicy(
                                        policyRecord,
                                        covContact
                                    )
                                );
                            }
                        }
                    }
                }
            }

            Input_From_External_System__c input = builder.createInput(
                loadId,
                policyRecord,
                acc,
                mainInsured,
                carrier
            );
            if (input != null) {
                inputsToInsert.add(input);
            }
        }

        // Phase E: DML Execution
        if (!chiledObjectToDelete.isEmpty()) {
            handleDelete(chiledObjectToDelete);
        }
        if (!policiesToInsert.isEmpty()) {
            // Same Phase C race surface as the handleNotMain path:
            // parallel batches can both see Phase B return null for the
            // same policy number and attempt inserts. Route through the
            // upsert-by-external-id helper so the retry-on-DUPLICATE_VALUE
            // logic applies.
            handleUpsertByExternalId(
                policiesToInsert,
                Life_Policy__c.Batch_External_ID__c,
                'Life Policies'
            );
        }
        if (!policiesToUpdate.isEmpty()) {
            handleUpdate(policiesToUpdate, 'Life Policies');
        }
        if (!coversToInsert.isEmpty()) {
            handleInsert(coversToInsert, 'Policy Coverages');
        }
        if (!insuredPersonOnPoliciesToInsert.isEmpty()) {
            handleInsert(
                insuredPersonOnPoliciesToInsert,
                'Insured Person On Policies'
            );
        }
        if (!inputsToInsert.isEmpty()) {
            handleInsert(inputsToInsert, 'External Inputs');
        }
        markStagingComplete(scope);
    }

    /**
     * Returns the primary insured identity to use for Customer (Contact)
     * creation. Prefers YeshutMevutach (the insured person on the policy),
     * but falls back to YeshutLakoach (the policyholder) when YeshutMevutach
     * is missing or has a blank ID. The synthesised YeshutMevutach carries
     * only the identity fields that exist on YeshutLakoach (id + names);
     * downstream PratBuilder.createContact tolerates the rest being null.
     *
     * Why: the business rule is that every Elementary policy must produce
     * BOTH a Household (Account) and a Customer (Contact). Before this
     * fallback, a payload that only carried YeshutLakoach (the common case
     * for several elementary carriers) created the Household but no
     * Customer, and the policy itself was then dropped in Phase D as
     * "Missing Insured".
     */
    @TestVisible
    private ProdukziaWrapper.YeshutMevutach resolvePrimaryInsured(
        ProdukziaWrapper.PolicyPayload policy
    ) {
        if (policy == null) {
            return null;
        }
        if (
            policy.YeshutMevutach != null &&
            String.isNotBlank(policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
        ) {
            return policy.YeshutMevutach;
        }
        if (
            policy.YeshutLakoach != null &&
            String.isNotBlank(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH)
        ) {
            ProdukziaWrapper.YeshutMevutach synth = new ProdukziaWrapper.YeshutMevutach();
            synth.MISPAR_ZIHUY_LAKOACH = policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH;
            synth.SHEM_PRATI = policy.YeshutLakoach.SHEM_PRATI;
            synth.SHEM_MISHPACHA = policy.YeshutLakoach.SHEM_MISHPACHA;
            return synth;
        }
        return null;
    }

    private void handleMainElementary(
        SObject[] scope,
        Load_Identifier__c log,
        Account carrier
    ) {
        if (carrier == null) {
            throw new IllegalArgumentException(
                'לא ניתן לעבד פוליסות אלמנטרי ללא חברת ביטוח. יש לבחור חברת ביטוח ולהעלות את הקובץ מחדש.'
            );
        }

        Set<String> accountIds = new Set<String>();
        Set<String> contactIds = new Set<String>();
        Set<String> policyIds = new Set<String>();
        Set<String> agentIds = new Set<String>();

        // Phase A: Collection
        for (SObject s : scope) {
            Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload policy = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stagingRecord.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );

            if (
                policy.YeshutLakoach != null &&
                isUsableId(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH)
            ) {
                accountIds.add(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH);
            } else if (
                policy.YeshutMevutach != null &&
                isUsableId(policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH)
            ) {
                accountIds.add(policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH);
            }

            // Insured (Contact) collection: prefer YeshutMevutach, but fall
            // back to YeshutLakoach so an Elementary policy that only carries
            // the policyholder details still gets a Customer record (every
            // policy must produce both Household + Customer per business rule).
            ProdukziaWrapper.YeshutMevutach primaryInsured = resolvePrimaryInsured(
                policy
            );
            if (
                primaryInsured != null &&
                isUsableId(primaryInsured.MISPAR_ZIHUY_LAKOACH)
            ) {
                contactIds.add(primaryInsured.MISPAR_ZIHUY_LAKOACH);
            }

            if (isUsableId(policy.MISPAR_POLISA_NAKI)) {
                policyIds.add(policy.MISPAR_POLISA_NAKI);

                // Phase A seeds all three key forms so Phase B finds EPs
                // regardless of which key generation they were created under:
                //   bare NAKI       — very old EPs (pre-household key)
                //   NAKI__household — legacy EPs (pre-branch key)
                //   NAKI__household__branch — current EPs
                String phaseAHouseholdId = (policy.YeshutLakoach != null &&
                    String.isNotBlank(
                        policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                    ))
                    ? policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                    : (policy.YeshutMevutach != null
                          ? policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                          : null);
                if (String.isNotBlank(phaseAHouseholdId)) {
                    policyIds.add(
                        policy.MISPAR_POLISA_NAKI + '__' + phaseAHouseholdId
                    );
                    policyIds.add(
                        policy.MISPAR_POLISA_NAKI + '__' + phaseAHouseholdId + '__' + branchToken(policy)
                    );
                }
            }

            if (isUsableId(policy.MPR_MEFITZ_BE_YATZRAN)) {
                agentIds.add(policy.MPR_MEFITZ_BE_YATZRAN);
            }
        }

        // Phase B: Database Preparation
        Map<String, Agent_Number__c> agentsByAgentNumber = new Map<String, Agent_Number__c>();
        for (Agent_Number__c agent : [
            SELECT
                Id,
                Agent_Number_in_the_Insure__c,
                Contact_Person_Joint_Agent_Name__c
            FROM Agent_Number__c
            WHERE Agent_Number_in_the_Insure__c IN :agentIds
        ]) {
            agentsByAgentNumber.put(
                String.valueOf(agent.Agent_Number_in_the_Insure__c),
                agent
            );
        }

        Map<String, Account> accountsByExternalId = new Map<String, Account>();
        for (Account acc : [
            SELECT Id, Batch_External_ID__c, National_ID__c
            FROM Account
            WHERE
                Batch_External_ID__c IN :accountIds
                OR National_ID__c IN :accountIds
        ]) {
            putAccountByKey(accountsByExternalId, acc);
        }

        Map<String, Contact> contactsByExternalId = new Map<String, Contact>();
        for (Contact con : [
            SELECT Id, Batch_External_ID__c, National_ID__c
            FROM Contact
            WHERE
                Batch_External_ID__c IN :contactIds
                OR National_ID__c IN :contactIds
        ]) {
            putContactByKey(contactsByExternalId, con);
        }

        Map<String, Elementary_Policy__c> policiesByNumber = new Map<String, Elementary_Policy__c>();
        for (Elementary_Policy__c pol : [
            SELECT
                Id,
                Policy_Number__c,
                Unique_Policy_Number__c,
                Household__c,
                Household__r.National_ID__c,
                Insured_Person__c,
                Insured_Person__r.National_ID__c
            FROM Elementary_Policy__c
            WHERE
                Insurance_Company__c = :carrier.Id
                AND (Unique_Policy_Number__c IN :policyIds
                OR Policy_Number__c IN :policyIds)
        ]) {
            if (pol.Unique_Policy_Number__c != null) {
                policiesByNumber.put(pol.Unique_Policy_Number__c, pol);
            } else if (pol.Policy_Number__c != null) {
                policiesByNumber.put(pol.Policy_Number__c, pol);
            }
        }

        List<Account> accountsToInsert = new List<Account>();
        List<Contact> contactsToInsert = new List<Contact>();
        List<Elementary_Policy__c> policiesToInsert = new List<Elementary_Policy__c>();
        // Fix 2: keyed by Id so a same-branch endorsement row that re-matches an
        // already-adopted existing EP folds into ONE update entry (last-write)
        // instead of queuing the same Id twice (which would fail the DML).
        Map<Id, Elementary_Policy__c> policiesToUpdateById = new Map<Id, Elementary_Policy__c>();
        List<Policy_Coverage__c> coversToInsert = new List<Policy_Coverage__c>();
        List<Input_From_External_System__c> inputsToInsert = new List<Input_From_External_System__c>();

        Map<String, Account> newAccountsMap = new Map<String, Account>();
        Map<String, Contact> newContactsMap = new Map<String, Contact>();
        // Intra-batch dedup (transient, in-memory only — NOT a persistent key
        // and no ElementaryPratBuilder change). Mirrors the Life path's
        // newPoliciesMap. Closes the residual same-chunk window: two
        // byte-identical rows in the same scope-5 chunk both see "not found" in
        // the Phase-B re-query (neither is committed yet) and would both INSERT.
        // Key = policyNumber__household__branch — strictly finer than the
        // persistent bare Unique_Policy_Number__c, so it can never merge rows the
        // persistent key keeps apart (grain-neutral).
        Map<String, Elementary_Policy__c> newPoliciesMap = new Map<String, Elementary_Policy__c>();

        // Task 6: coverage dedup. Same-(policy,household) rows now MERGE into one
        // EP (Task 5), so within-file endorsement rows (Harel) and re-uploads can
        // UNION their Kisuim and create DUPLICATE Policy_Coverage__c. We dedup by
        // a coverage key (EP identity | branch | coverage-code). The Set is seeded
        // from the coverages already persisted on the matched EPs so a re-upload
        // does not re-insert; new same-chunk dupes check-and-add in Phase D below.
        // EP identity = Unique_Policy_Number__c (the 2-part NAKI__household key
        // every EP is stamped with). Cross-batch concurrent races are out of
        // scope (see project_ayalon_duplicate_ep_race_serverside).
        Set<String> seenCoverageKeys = new Set<String>();
        // Task 7: per-EP running set of composite-RT FAMILIES (Mandatory,
        // Comprehensive, Third_Party, Structure, Contents), keyed by the 2-part EP
        // key (NAKI__household = Unique_Policy_Number__c). As branch rows accumulate
        // onto one EP across Phase D iterations, the composite EP RecordType is
        // (re)derived from this distinct family set. Families are resolved via
        // ElementaryPratBuilder.resolveFamily — Hebrew RECORD_TYPE first, numeric
        // branch prefix as fallback.
        Map<String, Set<String>> branchesByEpKey = new Map<String, Set<String>>();

        // Branch-premium breakdown: capture the Hebrew-resolved family per
        // (EP fullKey | branch) at the SAME site the composite RT is derived, so
        // the Phase E recompute can bucket each branch's premium subtotal into the
        // motor breakdown fields (Mandatory_/Comprehensive_/Third_Party_Insurance_
        // Premium__c) WITHOUT re-deriving family from the bare numeric branch code
        // (which cannot disambiguate e.g. Shomera 739=חובה vs 730=מקיף).
        Map<String, String> familyByKeyBranch = new Map<String, String>();
        // (EP fullKey | branch) -> MOTOR breakdown family, captured ONLY from the
        // Hebrew RECORD_TYPE motor token (never the numeric prefix). Phase E uses
        // THIS map (not familyByKeyBranch) to attribute the motor breakdown fields,
        // so non-motor branches whose numeric code collides with a motor prefix
        // (דירה 388, הכל בה 390, הנדסי 032, אחר 0xx) never leak into them.
        Map<String, String> motorFamilyByKeyBranch = new Map<String, String>();

        // Task 8 (ledger): method-scope maps populated in Phase B / Phase E and
        // read in Phase E (and Task 9). Declared here so the Phase E ledger build
        // can see them regardless of the matched/insert/update branch.
        //
        // Idempotency: existing ledger keys for the matched EPs, as
        // epId|branch|tosefet. Phase E skips any endorsement whose key is present.
        Set<String> existingLedgerKeys = new Set<String>();
        // Base-missing guard: branches that already have a coverage in the org for
        // a matched EP (keyed by EP Id). A tosefet>0 entry whose base (Initial) is
        // absent in this file is NOT an error if the branch already exists here.
        Map<Id, Set<String>> existingBranchesByEp = new Map<Id, Set<String>>();
        // Phase E EP-Id resolution map (NAKI__household -> EP Id). Built on BOTH
        // the insert path (inside the policiesToInsert block) AND unconditionally
        // for updated/adopted EPs, so insert-only, update-only and mixed batches
        // all resolve correctly.
        Map<String, Id> epIdByFullKey = new Map<String, Id>();
        // Task 9 inputs (captured here in Task 8): carrier aggregation mode per
        // epId|branch, inception (earliest/Initial Start_Date) per EP, and which
        // EPs have seen an Initial ledger row.
        Map<String, String> modeByEpBranch = new Map<String, String>();
        Map<Id, Date> inceptionByEp = new Map<Id, Date>();
        Set<Id> inceptionInitialSeen = new Set<Id>();
        // T10 deterministic EP dates (Phase E is the SOLE writer of these now that
        // createPolicy no longer writes them on the update path). Populated in
        // buildElementaryLedger, consumed in the recompute loop — mirrors the
        // inceptionByEp lifecycle.
        //   firstEffectiveByEp = earliest endorsement TAARICH_PRODUKZIA in scope.
        //     Consumed as min(chunkMin, stored) so it is ORDER-INDEPENDENT across
        //     split chunks / cross-file re-uploads (never moves forward).
        //   currentDatesByEp = the Effective/Expiration/Insurance_End trio from the
        //     TOP-LEVEL payload of the HIGHEST-GIRSAT_TOSEFET row for the EP (the
        //     carrier's authoritative-latest policy state). The three dates move as
        //     a coherent SET (one winning row), never per-field independent max.
        Map<Id, Date> firstEffectiveByEp = new Map<Id, Date>();
        Map<Id, CurrentDates> currentDatesByEp = new Map<Id, CurrentDates>();

        Set<Id> matchedEpIds = new Set<Id>();
        for (Elementary_Policy__c pol : policiesByNumber.values()) {
            if (pol.Id != null) {
                matchedEpIds.add(pol.Id);
            }
        }

        // PRE-UPLOAD vs PRE-CHUNK discrimination (brownfield-seed double-count fix).
        // matchedEpIds is everything Phase B's org re-query found THIS chunk. In a
        // multi-chunk upload (Elementary = ONE LID-scoped batch, execute() per
        // scope-5 chunk, each chunk committed before the next), an EP CREATED in
        // chunk N is committed and then re-LOADED by chunk N+1's Phase B → it lands
        // in chunk N+1's matchedEpIds. Treating that as "pre-existing/brownfield"
        // seeds an Initial = its just-computed Premium_Amount__c ON TOP of its real
        // delta(s) → premium double-count (Ayalon: +401 across 4/18 EPs).
        //
        // The correct axis is EP creation time vs UPLOAD start, NOT ledger presence
        // and NOT "matched this chunk". An EP is genuinely pre-UPLOAD iff it was
        // created BEFORE this upload's Load_Identifier (log.CreatedDate). This:
        //   • single-chunk: a prior-month EP is < log.CreatedDate → still seeded;
        //     a this-upload EP can't be matched in its own creating chunk anyway.
        //   • multi-chunk: an EP created in chunk N is >= log.CreatedDate → EXCLUDED
        //     when chunk N+1 re-loads it → no reseed.
        //   • chained late-chunk batch (finish() spawns a NEW instance, so Stateful
        //     members are lost): the chained run reads the SAME log.CreatedDate and
        //     the SAME persisted EP.CreatedDate values, so its discrimination is
        //     identical — no in-memory accumulator needed.
        // PRESERVED: a true prior-upload EP (premium set, zero ledger because the
        // ledger is new) that gets a new endorsement THIS upload is < log.CreatedDate
        // → stays in preUploadEpIds → still seeded (legacy premium + new delta).
        Set<Id> preUploadEpIds = new Set<Id>();
        if (!matchedEpIds.isEmpty()) {
            for (Elementary_Policy__c epPre : [
                SELECT Id
                FROM Elementary_Policy__c
                WHERE Id IN :matchedEpIds AND CreatedDate < :log.CreatedDate
            ]) {
                preUploadEpIds.add(epPre.Id);
            }
        }
        if (!matchedEpIds.isEmpty()) {
            for (Policy_Coverage__c existingCover : [
                SELECT
                    Branch__c,
                    Code_Coverage_Appendix__c,
                    Name,
                    Elementary_Policy__c,
                    Elementary_Policy__r.Unique_Policy_Number__c
                FROM Policy_Coverage__c
                WHERE Elementary_Policy__c IN :matchedEpIds
            ]) {
                String epKey = existingCover.Elementary_Policy__r != null
                    ? existingCover.Elementary_Policy__r.Unique_Policy_Number__c
                    : null;
                seenCoverageKeys.add(
                    coverageDedupKey(
                        epKey,
                        existingCover.Branch__c,
                        existingCover.Code_Coverage_Appendix__c,
                        existingCover.Name
                    )
                );
                // Task 7: seed the branch set from coverages already persisted on
                // a matched (re-uploaded / cross-chunk) EP so the composite RT
                // reflects ALL branches, not just this chunk's new rows.
                if (
                    epKey != null && String.isNotBlank(existingCover.Branch__c)
                ) {
                    Set<String> seedSet = branchesByEpKey.get(epKey);
                    if (seedSet == null) {
                        seedSet = new Set<String>();
                        branchesByEpKey.put(epKey, seedSet);
                    }
                    // Brownfield covers carry only the branch CODE (no Hebrew
                    // RECORD_TYPE), so resolveFamily falls back to the numeric
                    // prefix here. If a later live row for the same branch carries
                    // the Hebrew type it re-supplies the correct family into the set.
                    String seedFam = ElementaryPratBuilder.resolveFamily(
                        null,
                        existingCover.Branch__c.trim()
                    );
                    if (String.isNotBlank(seedFam)) {
                        seedSet.add(seedFam);
                    }
                }
                // Task 8: base-missing guard — record which branches already exist
                // in the org (by EP Id), so a tosefet>0 endorsement whose Initial
                // is absent in THIS file but whose branch exists in a prior month
                // is NOT treated as base-missing.
                if (
                    existingCover.Elementary_Policy__c != null &&
                    String.isNotBlank(existingCover.Branch__c)
                ) {
                    if (
                        !existingBranchesByEp.containsKey(
                            existingCover.Elementary_Policy__c
                        )
                    ) {
                        existingBranchesByEp.put(
                            existingCover.Elementary_Policy__c,
                            new Set<String>()
                        );
                    }
                    existingBranchesByEp.get(existingCover.Elementary_Policy__c)
                        .add(existingCover.Branch__c.trim());
                }
            }
            // Task 8: idempotency — existing ledger keys for the matched EPs.
            for (Addition__c existingAdd : [
                SELECT Elementary_Policy__c, Branch__c, Tosefet_Version__c
                FROM Addition__c
                WHERE Elementary_Policy__c IN :matchedEpIds
            ]) {
                existingLedgerKeys.add(
                    existingAdd.Elementary_Policy__c +
                        '|' +
                        existingAdd.Branch__c +
                        '|' +
                        existingAdd.Tosefet_Version__c
                );
            }
        }

        // Task 8 / Task 9 BROWNFIELD SNAPSHOT (captured BEFORE this batch inserts
        // any ledger rows): EPs that existed pre-batch AND had ZERO prior ledger
        // rows are the ones that need an Initial seed (= their current
        // Premium_Amount__c) so a later recompute does not zero legacy premium.
        // Decide eligibility from THIS snapshot, NOT a post-insert re-query (which
        // would see this batch's own new rows and skip the seed on the common
        // monthly-update case). Read in Task 9.
        Set<Id> epIdsWithExistingLedger = new Set<Id>();
        for (String k : existingLedgerKeys) {
            epIdsWithExistingLedger.add((Id) k.substringBefore('|'));
        }
        // pre-UPLOAD EPs (created before this upload's LID), NOT merely matched this
        // chunk — see the preUploadEpIds note above. removeAll(existing-ledger) is
        // kept: it still correctly stops re-seeding a legit pre-existing EP that
        // already received its Initial seed in an earlier chunk of THIS upload.
        Set<Id> brownfieldSeedEpIds = new Set<Id>(preUploadEpIds);
        brownfieldSeedEpIds.removeAll(epIdsWithExistingLedger); // minus any w/ ledger

        // Phase C: Entity Processing (Loop 1 - Accounts & Contacts)
        for (SObject s : scope) {
            Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload policy = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stagingRecord.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );

            ProdukziaWrapper.YeshutLakoach lakoach = policy.YeshutLakoach;
            String householdId = null;

            if (
                lakoach == null || String.isBlank(lakoach.MISPAR_ZIHUY_LAKOACH)
            ) {
                if (policy.YeshutMevutach != null) {
                    lakoach = new ProdukziaWrapper.YeshutLakoach();
                    lakoach.MISPAR_ZIHUY_LAKOACH = policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH;
                    lakoach.SHEM_PRATI = policy.YeshutMevutach.SHEM_PRATI;
                    lakoach.SHEM_MISHPACHA = policy.YeshutMevutach.SHEM_MISHPACHA;
                }
            }

            // PFS-412: guard synthesis with isUsableId (not isNotBlank) so a
            // sentinel/anonymized id ('000' / all-zeros) does NOT synthesize a
            // junk Household. Such a policy then fails cleanly in Phase D as
            // "Missing Household or Insured" instead of creating placeholder records.
            if (lakoach != null && isUsableId(lakoach.MISPAR_ZIHUY_LAKOACH)) {
                householdId = lakoach.MISPAR_ZIHUY_LAKOACH;
                Account acc = accountsByExternalId.get(householdId);
                if (acc == null) {
                    acc = newAccountsMap.get(householdId);
                }
                if (acc == null) {
                    acc = builder.createAccount(
                        lakoach,
                        log.Selected_Owner__c,
                        log.Selected_Profit_Center__c
                    );
                    if (acc != null) {
                        accountsToInsert.add(acc);
                        newAccountsMap.put(householdId, acc);
                    }
                }
            }

            // Always try to create a Customer (Contact) for the policy,
            // falling back to YeshutLakoach when YeshutMevutach is missing
            // or has a blank ID. This guarantees every Household has a
            // matching Customer instead of an orphan Account.
            ProdukziaWrapper.YeshutMevutach primaryInsured = resolvePrimaryInsured(
                policy
            );
            // PFS-412: isUsableId (not isNotBlank) — a sentinel/all-zeros insured
            // id must not synthesize a junk Contact.
            if (
                primaryInsured != null &&
                isUsableId(primaryInsured.MISPAR_ZIHUY_LAKOACH)
            ) {
                String cid = primaryInsured.MISPAR_ZIHUY_LAKOACH;
                Contact existingCon = contactsByExternalId.get(cid);
                if (existingCon == null) {
                    existingCon = newContactsMap.get(cid);
                }
                if (existingCon == null) {
                    Account householdRef = new Account(
                        Batch_External_ID__c = householdId
                    );
                    Contact newCon = builder.createContact(
                        primaryInsured,
                        householdRef,
                        log.Selected_Owner__c,
                        log.Selected_Profit_Center__c,
                        log.Selected_Sell_Rep__c
                    );
                    if (newCon != null) {
                        contactsToInsert.add(newCon);
                        newContactsMap.put(cid, newCon);
                    }
                }
            }
        }

        // Execute DML for Accounts and Contacts
        if (!accountsToInsert.isEmpty()) {
            handleUpsertByExternalId(
                accountsToInsert,
                Account.Batch_External_ID__c,
                'Accounts'
            );
        }
        if (!contactsToInsert.isEmpty()) {
            handleUpsertByExternalId(
                contactsToInsert,
                Contact.Batch_External_ID__c,
                'Contacts'
            );
        }

        // Refresh Maps after Insert
        accountsByExternalId.clear();
        for (Account acc : [
            SELECT Id, Batch_External_ID__c, National_ID__c
            FROM Account
            WHERE
                Batch_External_ID__c IN :accountIds
                OR National_ID__c IN :accountIds
        ]) {
            putAccountByKey(accountsByExternalId, acc);
        }

        contactsByExternalId.clear();
        for (Contact con : [
            SELECT Id, Batch_External_ID__c, National_ID__c
            FROM Contact
            WHERE
                Batch_External_ID__c IN :contactIds
                OR National_ID__c IN :contactIds
        ]) {
            putContactByKey(contactsByExternalId, con);
        }

        // Phase D: Policy & Coverage Processing (Loop 2)
        for (SObject s : scope) {
            Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload policy = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stagingRecord.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );

            String householdId = (policy.YeshutLakoach != null &&
                String.isNotBlank(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH))
                ? policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                : (policy.YeshutMevutach != null
                      ? policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                      : null);

            // Mirror the Phase C fallback: when YeshutMevutach is empty,
            // use YeshutLakoach so we look up (and link) the Contact that
            // Phase C synthesised from the policyholder's data.
            ProdukziaWrapper.YeshutMevutach primaryInsuredForPolicy = resolvePrimaryInsured(
                policy
            );
            String mainInsuredId = (primaryInsuredForPolicy != null)
                ? primaryInsuredForPolicy.MISPAR_ZIHUY_LAKOACH
                : null;

            Account acc = (householdId != null)
                ? accountsByExternalId.get(householdId)
                : null;
            Contact mainInsured = (mainInsuredId != null)
                ? contactsByExternalId.get(mainInsuredId)
                : null;

            if (acc == null || mainInsured == null) {
                Input_From_External_System__c errorInput = new Input_From_External_System__c();
                errorInput.Load_Identifier_Lookup__c = loadId;
                errorInput.Failed__c = true;
                errorInput.Error__c =
                    'Skipped Elementary Policy: Missing Household or Insured. ' +
                    'HouseholdId: ' +
                    householdId +
                    ', InsuredId: ' +
                    mainInsuredId;
                if (policy.MISPAR_POLISA_NAKI != null) {
                    errorInput.Policy_Number__c = policy.MISPAR_POLISA_NAKI;
                }
                inputsToInsert.add(errorInput);
                continue;
            }

            // Create/Update Elementary Policy.
            // EP key = NAKI__household__branch (3-part). Two rows with the same
            // policy number but different branches (e.g. חובה + מקיף) produce two
            // separate EPs, each updatable by future uploads that match on all
            // three parts. Look up in THREE tiers for backwards compatibility:
            //   1. NAKI__household__branch -> current EP (UPDATE same branch)
            //   2. NAKI__household         -> legacy EP created before branch was
            //                                 added to the key (adopt + re-key to 3-part)
            //   3. bare NAKI               -> very old EP (adopt + re-key to 3-part)
            // policiesByNumber is a LIVE working set: on a legacy match we remove
            // the old key and re-seat under the 3-part key after the stamp, so
            // a second row of the SAME branch matches via tier 1 and updates
            // correctly; a different-branch row misses all tiers and INSERTs a
            // fresh EP.
            String fullKey = elementaryUniqueKey(policy, householdId); // NAKI__household__branch
            Elementary_Policy__c policyRecord = policiesByNumber.get(fullKey);
            String matchedUnderKey = (policyRecord != null) ? fullKey : null;
            if (policyRecord == null) {
                String legacyTwoPart = policy.MISPAR_POLISA_NAKI + '__' + householdId;
                policyRecord = policiesByNumber.get(legacyTwoPart);
                if (policyRecord != null) {
                    matchedUnderKey = legacyTwoPart;
                }
            }
            if (policyRecord == null) {
                policyRecord = policiesByNumber.get(policy.MISPAR_POLISA_NAKI);
                if (policyRecord != null) {
                    matchedUnderKey = policy.MISPAR_POLISA_NAKI;
                }
            }

            // PFS-400: confirm the matched policy belongs to this row's
            // customer before treating it as an update.
            pfs400TotalRows++;
            Boolean pfs400Divergence = false;
            if (policyRecord != null) {
                Boolean belongsToThisRow = elementaryPolicyBelongsToCustomer(
                    policyRecord,
                    acc,
                    householdId
                );
                if (!belongsToThisRow) {
                    Boolean isOrphan = (policyRecord.Household__c == null &&
                    policyRecord.Insured_Person__c == null);
                    String entry;
                    if (isOrphan) {
                        entry =
                            'Elementary Policy ' +
                            policy.MISPAR_POLISA_NAKI +
                            ': creating new record alongside orphan ' +
                            policyRecord.Id +
                            ' under Household ' +
                            acc.Id;
                    } else {
                        entry =
                            'Elementary Policy ' +
                            policy.MISPAR_POLISA_NAKI +
                            ': existing record ' +
                            policyRecord.Id +
                            ' belongs to Household ' +
                            policyRecord.Household__c +
                            '; creating new record under Household ' +
                            acc.Id;
                    }
                    pfs400CollisionLog.add(entry);
                    pfs400DivergenceRows++;
                    policyRecord = null; // force INSERT branch
                    // The matched legacy EP belongs to a DIFFERENT customer —
                    // do NOT consume its map key (it stays adoptable by its
                    // rightful owner's row); just record that we diverged.
                    matchedUnderKey = null;
                    pfs400Divergence = true;
                }
            }

            // Intra-batch dedup: if this same policy+household+branch was already
            // queued for INSERT earlier in this chunk (e.g. duplicate row in the
            // file), reuse the queued EP so its coverages attach to the same record
            // instead of inserting a second. Different-branch rows produce a
            // different intraKey (NAKI__household__branch) and therefore never
            // collapse here — they correctly queue a fresh INSERT.
            String intraKey = elementaryUniqueKey(policy, householdId);
            if (policyRecord == null && newPoliciesMap.containsKey(intraKey)) {
                policyRecord = newPoliciesMap.get(intraKey); // merge onto queued EP
            }

            // Task 5: whether INSERT or UPDATE/adopt, the EP must end up keyed on
            // the 2-part key (NAKI__household). The builder unconditionally
            // rewrites Unique_Policy_Number__c to bare NAKI
            // (ElementaryPratBuilder ~126-128), so we re-stamp AFTER the build in
            // both branches. Past the missing-household guard above householdId
            // is always non-blank, so one stamp covers normal insert, divergent
            // insert, cross-branch UPDATE/merge, AND legacy bare self-migration
            // (regenerated from known parts).
            //
            // Three-way branch: after the intra-batch merge above, policyRecord
            // may be non-null with NO Id (it was merged onto a queued, not-yet-
            // inserted EP). That case must NOT run createPolicy again or queue an
            // update with a null Id — its coverages simply attach to the queued
            // EP below.
            if (policyRecord == null) {
                policyRecord = elementaryBuilder.createPolicy(
                    policy,
                    acc,
                    mainInsured,
                    null,
                    carrier,
                    agentsByAgentNumber,
                    log.Selected_Owner__c,
                    log.Selected_Profit_Center__c,
                    log.Selected_Sell_Rep__c
                );
                if (policyRecord != null) {
                    policyRecord.Unique_Policy_Number__c = fullKey;
                    policiesToInsert.add(policyRecord);
                    // Register the queued (no-Id) EP so a later DIFFERENT-branch
                    // row of the same policy+household MERGES onto it via the
                    // intra-batch block above (and its coverages attach to this
                    // same EP), instead of inserting a second.
                    newPoliciesMap.put(intraKey, policyRecord);
                }
            } else if (policyRecord.Id != null) {
                policyRecord = elementaryBuilder.createPolicy(
                    policy,
                    acc,
                    mainInsured,
                    policyRecord,
                    carrier,
                    agentsByAgentNumber,
                    log.Selected_Owner__c,
                    log.Selected_Profit_Center__c,
                    log.Selected_Sell_Rep__c
                );
                if (policyRecord != null) {
                    policyRecord.Unique_Policy_Number__c = fullKey;
                    policiesToUpdateById.put(policyRecord.Id, policyRecord);
                    // Live working set: drop the key this EP was matched under
                    // (bare NAKI on a legacy adoption) and re-seat under the
                    // 2-part key, so a later branch row of the same
                    // policy+household matches via tier 1 and MERGES onto this
                    // adopted EP (Option A reversed).
                    if (matchedUnderKey != null && matchedUnderKey != fullKey) {
                        policiesByNumber.remove(matchedUnderKey);
                    }
                    policiesByNumber.put(fullKey, policyRecord);
                    newPoliciesMap.put(intraKey, policyRecord);
                }
            }
            // else: policyRecord is a queued (no-Id) EP merged from an earlier
            // same-chunk branch row — already in policiesToInsert. Its coverages
            // for THIS branch are added below; nothing more to queue.

            // Task 7: accumulate this EP's running branch set and (re)derive the
            // composite RecordType from the DISTINCT set of branches. Since branch
            // rows now MERGE onto one EP (Task 5), the RT must reflect ALL branches
            // seen — not the single-branch RT createPolicy derives per row. This
            // overrides createPolicy's per-row RT and is authoritative; for a
            // single-branch EP it resolves to the same single RT. Unknown / mixed
            // combos fall back to 'Policy' (logged).
            if (policyRecord != null) {
                Set<String> epFamilies = branchesByEpKey.get(fullKey);
                if (epFamilies == null) {
                    epFamilies = new Set<String>();
                    branchesByEpKey.put(fullKey, epFamilies);
                }
                // Prefer the parser's Hebrew RECORD_TYPE (carrier-agnostic) over
                // the numeric branch prefix, so e.g. Shomera 739=חובה resolves to
                // Mandatory rather than colliding with the 73x Comprehensive prefix.
                String rowFamily = ElementaryPratBuilder.resolveFamily(
                    policy.RECORD_TYPE,
                    branchToken(policy)
                );
                if (String.isNotBlank(rowFamily)) {
                    epFamilies.add(rowFamily);
                    // Remember the Hebrew-authoritative family for THIS branch so the
                    // Phase E recompute can attribute the branch's premium subtotal to
                    // the right motor breakdown field. Keyed by (fullKey|branch); the
                    // branch token matches Addition__c.Branch__c written by createAddition.
                    familyByKeyBranch.put(
                        fullKey + '|' + branchToken(policy),
                        rowFamily
                    );
                    // Hebrew-only motor family for the breakdown fields (null for
                    // non-motor branches, so the numeric-prefix collision can't leak).
                    String motorFam = ElementaryPratBuilder.motorBreakdownFamily(
                        policy.RECORD_TYPE
                    );
                    if (motorFam != null) {
                        motorFamilyByKeyBranch.put(
                            fullKey + '|' + branchToken(policy),
                            motorFam
                        );
                    }
                }
                String compositeRt = ElementaryPratBuilder.compositeRtFromFamilies(
                    epFamilies
                );
                if (compositeRt == 'Policy' && epFamilies.size() > 1) {
                    System.debug(
                        LoggingLevel.WARN,
                        'Task7: composite RT fell back to Policy for EP ' +
                            fullKey +
                            ' families=' +
                            epFamilies
                    );
                }
                Schema.RecordTypeInfo rtInfo = Schema.SObjectType.Elementary_Policy__c.getRecordTypeInfosByDeveloperName()
                    .get(compositeRt);
                if (rtInfo != null) {
                    policyRecord.RecordTypeId = rtInfo.getRecordTypeId();
                }
            }

            // Process Coverages
            if (policy.Kisuim != null && !policy.Kisuim.isEmpty()) {
                // Task 6: the payload's Kisuim are all one branch (HEADER_BRANCH
                // is on the row, not the Kisui), so the per-branch Kisui count is
                // simply this row's Kisuim size. Single-Kisui -> set the branch
                // total as the coverage premium; multi-Kisui -> null.
                String branchCode = branchToken(policy);
                Boolean singleKisuiBranch = (policy.Kisuim.size() == 1);
                // Per-Kisui PREMIUM is unrecoverable from the file (Recon #5 /
                // rec37); the branch rec30 total lives on the payload
                // (policy.PREMIUM). When the branch has a SINGLE Kisui that
                // Kisui's premium == the branch total, so seed it onto the lone
                // Kisui for createCover to map. Multi-Kisui branches stay null.
                if (
                    singleKisuiBranch &&
                    String.isNotBlank(policy.PREMIUM) &&
                    String.isBlank(policy.Kisuim[0].PREMIUM)
                ) {
                    policy.Kisuim[0].PREMIUM = policy.PREMIUM;
                }
                for (ProdukziaWrapper.Kisui c : policy.Kisuim) {
                    // Dedup by EP identity (fullKey = NAKI__household, the value
                    // stamped to Unique_Policy_Number__c) | branch | coverage
                    // code. Same-(policy,household) rows that union in this chunk
                    // (within-file endorsements) or a re-upload must not create a
                    // duplicate coverage.
                    String coverKey = coverageDedupKey(
                        fullKey,
                        branchCode,
                        c.KOD_NISPACH_KISUY,
                        c.SHEM_KISUI_YATZRAN
                    );
                    if (seenCoverageKeys.contains(coverKey)) {
                        continue;
                    }
                    Policy_Coverage__c cover = elementaryBuilder.createCover(
                        c,
                        policyRecord,
                        acc,
                        mainInsured,
                        carrier,
                        log.Selected_Owner__c,
                        branchCode,
                        singleKisuiBranch
                    );
                    if (cover != null) {
                        seenCoverageKeys.add(coverKey);
                        coversToInsert.add(cover);
                    }
                }
            }

            Input_From_External_System__c input = elementaryBuilder.createInput(
                loadId,
                policyRecord,
                acc,
                mainInsured,
                carrier
            );
            if (input != null) {
                inputsToInsert.add(input);
            }
        }

        // Phase E: DML Execution
        if (!policiesToInsert.isEmpty()) {
            handleInsert(policiesToInsert, 'Elementary Policies');

            // Resolve covers AND inputs linked to brand-new policies.
            // Why: Elementary_Policy__c.Unique_Policy_Number__c is not flagged as
            // External ID and the field is managed-released, so the upsert-via-__r
            // reference pattern raises "is not an External ID or indexed field" on
            // insert. createInput() also leaves Elementary_Policy__c null because
            // policy.Id is null when called (policies not yet DML-inserted).
            // Resolve to Id in Apex now that the parent policies have Ids.
            // Fix 2: key ONLY on the branch-unique Unique_Policy_Number__c. The
            // bare Policy_Number__c is SHARED by two branch-EPs, so keying on it
            // would let an Input/Coverage attach to the wrong branch EP.
            Map<String, Id> newPolicyIdByNumber = new Map<String, Id>();
            for (Elementary_Policy__c p : policiesToInsert) {
                if (p.Id == null) {
                    continue;
                }
                if (p.Unique_Policy_Number__c != null) {
                    newPolicyIdByNumber.put(p.Unique_Policy_Number__c, p.Id);
                }
            }
            // Task 8: register freshly-INSERTED EPs in the merged Phase E
            // resolution map (updated/adopted EPs are added unconditionally
            // below). Without this, a fresh upload would build 0 Additions.
            epIdByFullKey.putAll(newPolicyIdByNumber);
            for (Policy_Coverage__c c : coversToInsert) {
                if (
                    c.Elementary_Policy__c == null &&
                    c.Elementary_Policy__r != null
                ) {
                    Id polId = newPolicyIdByNumber.get(
                        c.Elementary_Policy__r.Unique_Policy_Number__c
                    );
                    if (polId != null) {
                        c.Elementary_Policy__c = polId;
                        c.Elementary_Policy__r = null;
                    }
                }
            }
            for (Input_From_External_System__c i : inputsToInsert) {
                if (
                    i.Elementary_Policy__c == null &&
                    i.Elementary_Policy__r != null
                ) {
                    Id polId = newPolicyIdByNumber.get(
                        i.Elementary_Policy__r.Unique_Policy_Number__c
                    );
                    if (polId != null) {
                        i.Elementary_Policy__c = polId;
                    }
                    // Always clear the __r: Unique_Policy_Number__c is NOT an
                    // External ID, so leaving the reference set raises "is not an
                    // External ID or indexed field" on insert — even on a
                    // resolution miss (Input then inserts unlinked, by design).
                    i.Elementary_Policy__r = null;
                }
            }
        }
        if (!policiesToUpdateById.isEmpty()) {
            handleUpdate(policiesToUpdateById.values(), 'Elementary Policies');
        }
        if (!coversToInsert.isEmpty()) {
            handleInsert(coversToInsert, 'Policy Coverages');
        }

        // Task 8: merge updated/adopted EPs into the Phase E resolution map
        // (covers update-only AND mixed batches; insert-only entries were added
        // inside the insert block above). Done unconditionally so a re-upload
        // with ZERO inserts still resolves every existing policy.
        for (Elementary_Policy__c p : policiesByNumber.values()) {
            if (p.Id != null && p.Unique_Policy_Number__c != null) {
                epIdByFullKey.put(p.Unique_Policy_Number__c, p.Id);
            }
        }

        // ── Phase E: ledger (Additions) ──────────────────────────────────────
        // MasterDetail to EP + Affected_Coverage__c lookup both need resolved
        // Ids, so this runs AFTER the EP and coverage DML above. Base-missing
        // errors are appended to inputsToInsert and inserted with it below.
        List<Addition__c> additionsToInsert = buildElementaryLedger(
            scope,
            loadId,
            epIdByFullKey,
            coversToInsert,
            existingLedgerKeys,
            existingBranchesByEp,
            modeByEpBranch,
            inceptionByEp,
            inceptionInitialSeen,
            firstEffectiveByEp,
            currentDatesByEp,
            // INCEPTION GUARD — pass matchedEpIds (the full pre-chunk matched set),
            // NOT preUploadEpIds. This arg drives ONLY the BUG-2 inception guard at
            // the bottom of buildElementaryLedger: "do not move an already-matched
            // EP's inception FORWARD on a non-Initial-only row". Its correct scope
            // is "every EP that already has a committed inception" — which includes
            // an EP created in an EARLIER chunk of THIS SAME upload (it set its
            // inception then). Narrowing this to preUploadEpIds would let a later
            // chunk's non-Initial Start_Date overwrite that committed inception with
            // a WRONG later date (the recompute writes Insurance_Start_Date__c
            // unconditionally when inceptionByEp is non-null). matchedEpIds is the
            // regression-free choice: it can only ever decline to move inception
            // earlier (conservative), never corrupt a committed value.
            //
            // LIMITATION (chunk-local state): inceptionByEp is rebuilt every
            // execute() chunk, so the guard reasons only about THIS chunk's rows. A
            // truly correct inception across split chunks would need cross-chunk
            // accumulation, which is out of scope for this premium-double-count fix.
            // matchedEpIds keeps the conservative behavior; preUploadEpIds would
            // make it actively wrong. The premium seed (above) DOES need the
            // pre-UPLOAD set — the two guards have different correct inputs.
            matchedEpIds,
            inputsToInsert
        );

        if (!inputsToInsert.isEmpty()) {
            handleInsert(inputsToInsert, 'External Inputs');
        }

        // Task 9 — SNAPSHOT brownfield guard: a snapshot-carrier (Shirbit)
        // instance FULLY RESTATES its branch total in this upload, so a legacy
        // baseline is NOT a missing base that needs seeding — it would be
        // DOUBLE-COUNTED. The seed lands in the null-branch '' bucket (delta,
        // summed = 900) while the incoming snapshot row lands in its real-branch
        // bucket (latest = 1000); recompute would then total 1900 instead of the
        // correct 1000. So drop any EP whose incoming AGGREGATION_MODE is
        // 'snapshot' from the seed set. modeByEpBranch (epId|branch -> mode) is
        // fully populated by buildElementaryLedger above (carrier/file-level
        // mode is uniform across an upload, so any snapshot branch ⇒ snapshot
        // EP). Delta/unknown EPs keep the seed. NOTE: a legacy branch ABSENT
        // from the new snapshot upload is intentionally dropped from the
        // recompute — correct under the snapshot full-restatement assumption
        // (Shirbit = snapshot-not-delta, never sum).
        Set<Id> snapshotModeEpIds = new Set<Id>();
        for (String k : modeByEpBranch.keySet()) {
            if (modeByEpBranch.get(k) == 'snapshot') {
                snapshotModeEpIds.add((Id) k.substringBefore('|'));
            }
        }
        brownfieldSeedEpIds.removeAll(snapshotModeEpIds);

        // Task 9 — Brownfield baseline: pre-existing EPs that had ZERO prior
        // ledger rows (per the pre-batch snapshot brownfieldSeedEpIds, NOT a
        // post-insert re-query) seed ONE Initial Addition = their CURRENT
        // Premium_Amount__c. Recompute (below) then layers THIS batch's deltas
        // ON TOP of legacy premium instead of zeroing it. Eligibility is read
        // from the pre-batch snapshot so the common monthly-update case (legacy
        // EP receiving a new endorsement) still seeds: a post-insert re-query
        // would see this batch's own new rows and skip the seed, wiping the
        // legacy base.
        if (!brownfieldSeedEpIds.isEmpty()) {
            List<Addition__c> baselineSeeds = new List<Addition__c>();
            for (Elementary_Policy__c ep : [
                SELECT Id, Premium_Amount__c
                FROM Elementary_Policy__c
                WHERE Id IN :brownfieldSeedEpIds AND Premium_Amount__c != NULL
            ]) {
                Addition__c seed = new Addition__c();
                seed.Elementary_Policy__c = ep.Id;
                seed.Addition_Type__c = 'Initial';
                seed.Tosefet_Version__c = '0';
                seed.Premium_Delta__c = ep.Premium_Amount__c;
                // Branch__c left null: the seed represents the legacy aggregate,
                // not a single branch; it joins the '' branch bucket in recompute
                // (delta mode, summed).
                baselineSeeds.add(seed);
            }
            if (!baselineSeeds.isEmpty()) {
                handleInsert(baselineSeeds, 'Policy Changes (baseline)');
            }
        }

        if (!additionsToInsert.isEmpty()) {
            handleInsert(additionsToInsert, 'Policy Changes');
        }

        // ── Phase E: premium recompute-from-children (carrier-aware) ─────────
        // Task 9 — EP.Premium_Amount__c is a recompute from the LEDGER
        // (Addition__c.Premium_Delta__c), NOT from coverage premium and NOT an
        // incremental +=. Per EP: group its ledger rows by Branch__c; per branch
        // apply the carrier AGGREGATION_MODE (delta -> SUM the branch's deltas;
        // snapshot/Shirbit -> take the LATEST instance only, never summed;
        // missing -> delta); then SUM across branches and write Premium_Amount__c.
        // Re-querying ALL ledger rows (this batch's deltas + the brownfield seed +
        // any prior rows) makes recompute from-children and idempotent across
        // chunks/re-uploads. NEVER floored: negatives/cancellations legitimately
        // net to 0 or below. This is the single canonical premium writer and runs
        // LAST, so it wins over createPolicy's update-path premium write (T10 will
        // remove that write; this ordering preserves correctness until then).
        Set<Id> touchedEpIds = new Set<Id>(epIdByFullKey.values()); // inserts + updates
        if (!touchedEpIds.isEmpty()) {
            Map<Id, List<Addition__c>> ledgerByEp = new Map<Id, List<Addition__c>>();
            for (Addition__c a : [
                SELECT
                    Elementary_Policy__c,
                    Branch__c,
                    Tosefet_Version__c,
                    Premium_Delta__c
                FROM Addition__c
                WHERE Elementary_Policy__c IN :touchedEpIds
            ]) {
                if (!ledgerByEp.containsKey(a.Elementary_Policy__c)) {
                    ledgerByEp.put(
                        a.Elementary_Policy__c,
                        new List<Addition__c>()
                    );
                }
                ledgerByEp.get(a.Elementary_Policy__c).add(a);
            }

            // T10 First_Effective reconciliation: the chunk-local
            // firstEffectiveByEp only sees THIS scope's production dates. Min it
            // against the STORED First_Effective_Date__c so an earlier date that
            // arrived in a prior chunk / earlier file (incl. brownfield legacy EPs
            // whose later file carries only a newer endorsement) is never moved
            // forward. This makes Phase E the order-independent canonical writer.
            Map<Id, Date> storedFirstEffective = new Map<Id, Date>();
            for (Elementary_Policy__c ep : [
                SELECT Id, First_Effective_Date__c
                FROM Elementary_Policy__c
                WHERE Id IN :touchedEpIds
            ]) {
                storedFirstEffective.put(ep.Id, ep.First_Effective_Date__c);
            }

            // Invert fullKey -> epId so the per-branch family captured during RT
            // derivation (familyByKeyBranch, keyed fullKey|branch) is reachable from
            // the recompute, which works in epId|branch space.
            Map<Id, String> fullKeyByEpId = new Map<Id, String>();
            for (String fk : epIdByFullKey.keySet()) {
                fullKeyByEpId.put(epIdByFullKey.get(fk), fk);
            }

            List<Elementary_Policy__c> premiumUpdates = new List<Elementary_Policy__c>();
            for (Id epId : touchedEpIds) {
                List<Addition__c> rows = ledgerByEp.get(epId);
                if (rows == null) {
                    continue;
                }
                Map<String, List<Addition__c>> byBranch = new Map<String, List<Addition__c>>();
                for (Addition__c r : rows) {
                    String b = (r.Branch__c == null) ? '' : r.Branch__c;
                    if (!byBranch.containsKey(b)) {
                        byBranch.put(b, new List<Addition__c>());
                    }
                    byBranch.get(b).add(r);
                }
                Decimal premium = 0;
                // Motor branch-premium breakdown, recomputed (full restatement) each
                // run alongside the total. Mandatory=חובה, Comprehensive=מקיף,
                // Third_Party=צד ג'. Non-motor branches (Structure/Contents) carry no
                // breakdown field and are intentionally excluded from these three.
                Decimal mandatoryTotal = 0;
                Decimal comprehensiveTotal = 0;
                Decimal thirdPartyTotal = 0;
                Boolean hasMotorBranch = false;
                String epFullKey = fullKeyByEpId.get(epId);
                for (String b : byBranch.keySet()) {
                    String mode = modeByEpBranch.get(epId + '|' + b);
                    if (mode == null) {
                        mode = 'delta';
                    }
                    Decimal branchTotal = 0;
                    if (mode == 'snapshot') {
                        // Shirbit snapshot: branch total = the LATEST instance
                        // only (never summed across endorsements).
                        branchTotal = latestDelta(byBranch.get(b));
                    } else {
                        // delta (and 'unknown' Menora -> safest available = sum)
                        if (mode != 'delta') {
                            System.debug(
                                LoggingLevel.WARN,
                                'Premium recompute: unknown AGGREGATION_MODE "' +
                                    mode +
                                    '" for EP ' +
                                    epId +
                                    ' branch "' +
                                    b +
                                    '" — summing deltas (safest available).'
                            );
                        }
                        for (Addition__c r : byBranch.get(b)) {
                            if (r.Premium_Delta__c != null) {
                                branchTotal += r.Premium_Delta__c;
                            }
                        }
                    }
                    premium += branchTotal;

                    // Attribute this branch's subtotal to a motor breakdown field
                    // via the Hebrew-only motor family captured at RT derivation.
                    // NO numeric-prefix fallback here (see motorBreakdownFamily): a
                    // branch with no Hebrew motor token is NOT a vehicle branch — its
                    // premium stays in the total (added above) but must never leak
                    // into the motor breakdown fields. This is what kept דירה 388,
                    // הכל בה 390, הנדסי 032, אחר 0xx out of Mandatory/Comp/Third_Party.
                    String fam = (epFullKey != null)
                        ? motorFamilyByKeyBranch.get(epFullKey + '|' + b)
                        : null;
                    if (fam == 'Mandatory') {
                        mandatoryTotal += branchTotal;
                        hasMotorBranch = true;
                    } else if (fam == 'Comprehensive') {
                        comprehensiveTotal += branchTotal;
                        hasMotorBranch = true;
                    } else if (fam == 'Third_Party') {
                        thirdPartyTotal += branchTotal;
                        hasMotorBranch = true;
                    }
                }
                Elementary_Policy__c upd = new Elementary_Policy__c(Id = epId);
                upd.Premium_Amount__c = premium; // single canonical writer; never floored
                // Populate the motor breakdown only when the EP actually has a motor
                // branch, so non-motor EPs keep these fields null (as before). Full
                // restatement each recompute keeps them idempotent across re-uploads.
                if (hasMotorBranch) {
                    upd.Mandatory_Insurance_Premium__c = mandatoryTotal;
                    upd.Comprehensive_Insurance_Premium__c = comprehensiveTotal;
                    upd.Third_Party_Insurance_Premium__c = thirdPartyTotal;
                } else {
                    // Full restatement: a non-motor EP must have NO breakdown. Null
                    // explicitly (not skip) so a re-upload that re-classifies a branch
                    // as non-motor self-heals a previously-written value — true
                    // idempotency. Without this, a stale breakdown survives forever.
                    upd.Mandatory_Insurance_Premium__c = null;
                    upd.Comprehensive_Insurance_Premium__c = null;
                    upd.Third_Party_Insurance_Premium__c = null;
                }
                if (inceptionByEp.get(epId) != null) {
                    // Inception = earliest Initial (tosefet 0) / earliest instance
                    // Start_Date from the ledger, NOT the endorsement coverage
                    // start createPolicy wrote.
                    upd.Insurance_Start_Date__c = inceptionByEp.get(epId);
                }

                // T10 — Phase E is now the SOLE deterministic writer of the four
                // remaining EP date fields (createPolicy no longer writes them on
                // the update path). Never null out an existing value: write only
                // when this batch resolved a non-null date.
                //
                // First_Effective = min(chunk-earliest TAARICH_PRODUKZIA, stored).
                Date chunkFe = firstEffectiveByEp.get(epId);
                Date storedFe = storedFirstEffective.get(epId);
                Date resolvedFe;
                if (chunkFe == null) {
                    resolvedFe = storedFe;
                } else if (storedFe == null || chunkFe < storedFe) {
                    resolvedFe = chunkFe;
                } else {
                    resolvedFe = storedFe;
                }
                if (resolvedFe != null) {
                    upd.First_Effective_Date__c = resolvedFe;
                }

                // Effective / Expiration / Insurance_End = the highest-tosefet row's
                // TOP-LEVEL trio (carrier's authoritative-latest state), written as
                // a coherent set. CHUNK-LOCAL LIMITATION (mirrors inception, ~3221):
                // currentDatesByEp is rebuilt every execute(), so a LATER file
                // carrying a LOWER tosefet would still overwrite — unfixable without
                // a stored version field; out of scope for this change.
                CurrentDates cd = currentDatesByEp.get(epId);
                if (cd != null) {
                    if (cd.effective != null) {
                        upd.Effective_Date__c = cd.effective;
                    }
                    if (cd.expiration != null) {
                        upd.Expiration_Date__c = cd.expiration;
                    }
                    if (cd.insuranceEnd != null) {
                        upd.Insurance_End_Date__c = cd.insuranceEnd;
                    }
                }
                premiumUpdates.add(upd);
            }
            if (!premiumUpdates.isEmpty()) {
                handleUpdate(
                    premiumUpdates,
                    'Elementary Policies (premium recompute)'
                );
            }
        }

        markStagingComplete(scope);
    }

    /**
     * Task 8 — build the per-endorsement Addition__c ledger for an Elementary
     * chunk. One Addition__c per endorsement entry (idempotent), with the
     * sign-driven type from {@link ElementaryPratBuilder#createAddition}. Skips
     * entries whose (epId|branch|tosefet) key already exists, and synthesizes ONE
     * entry from the top-level payload fields when the Lambda has not yet started
     * emitting endorsements[] (SF-before-Lambda bridge).
     *
     * Emits a typed base-missing error ONLY when (BUG 1a) the payload carried
     * REAL endorsements[] AND (BUG 1b) no in-file Initial (tosefet 0) exists
     * ANYWHERE in the chunk for this policy+branch AND no org base exists. A
     * synthesized fallback row (empty endorsements[]) is the collapsed CURRENT
     * state and is never flagged base-missing. Appends base-missing error rows to
     * {@code inputsToInsert}.
     *
     * Inception (BUG 2): a non-Initial endorsement's Start_Date is captured for
     * {@code inceptionByEp} only when the EP is NEWLY created this batch (NOT in
     * {@code preBatchExistingEpIds}); a pre-existing EP receiving only non-Initial
     * rows keeps its stored Insurance_Start_Date__c. An Initial (tosefet 0) always
     * sets inception.
     */
    private List<Addition__c> buildElementaryLedger(
        SObject[] scope,
        String loadId,
        Map<String, Id> epIdByFullKey,
        List<Policy_Coverage__c> coversToInsert,
        Set<String> existingLedgerKeys,
        Map<Id, Set<String>> existingBranchesByEp,
        Map<String, String> modeByEpBranch,
        Map<Id, Date> inceptionByEp,
        Set<Id> inceptionInitialSeen,
        Map<Id, Date> firstEffectiveByEp,
        Map<Id, CurrentDates> currentDatesByEp,
        Set<Id> preBatchExistingEpIds,
        List<Input_From_External_System__c> inputsToInsert
    ) {
        // Coverage-Id lookup keyed by EP Id + branch; only single-Kisui branches
        // (count == 1) get an Affected_Coverage__c link — multi-Kisui stays null.
        Map<String, Id> singleCoverageIdByEpBranch = new Map<String, Id>();
        Map<String, Integer> coverageCountByEpBranch = new Map<String, Integer>();
        for (Policy_Coverage__c c : coversToInsert) {
            if (c.Elementary_Policy__c == null || c.Branch__c == null) {
                continue;
            }
            String k = c.Elementary_Policy__c + '|' + c.Branch__c;
            Integer n = coverageCountByEpBranch.get(k);
            coverageCountByEpBranch.put(k, n == null ? 1 : n + 1);
            singleCoverageIdByEpBranch.put(k, c.Id);
        }

        // BUG 1b — chunk-wide in-file Initial detection. A (policy,branch)'s
        // Initial (tosefet 0) may, defensively, arrive in a DIFFERENT staging row
        // of the same chunk than its endorsements. Pre-scan ALL staging rows in
        // scope and record the (NAKI|householdId|branchToken) keys that carry a
        // REAL tosefet-0 entry anywhere in the chunk, so the per-row base-missing
        // guard below counts a base present anywhere in-chunk. Only REAL
        // endorsements[] count here: a synthesized fallback row (empty
        // endorsements[]) is skipped entirely by BUG 1a below, so its collapsed
        // tosefet is irrelevant to Initial detection.
        Set<String> branchesWithInitialInChunk = new Set<String>();
        for (SObject s : scope) {
            Policy_Staging__c stgPre = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload polPre = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stgPre.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );
            if (polPre.endorsements == null || polPre.endorsements.isEmpty()) {
                continue; // synthesized fallback — no real Initial signal
            }
            String householdIdPre = (polPre.YeshutLakoach != null &&
                String.isNotBlank(polPre.YeshutLakoach.MISPAR_ZIHUY_LAKOACH))
                ? polPre.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                : (polPre.YeshutMevutach != null
                      ? polPre.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                      : null);
            if (String.isBlank(householdIdPre)) {
                continue;
            }
            String chunkKeyPre =
                elementaryUniqueKey(polPre, householdIdPre) +
                '|' +
                branchToken(polPre);
            for (ProdukziaWrapper.Endorsement e : polPre.endorsements) {
                String tvPre = String.isNotBlank(e.GIRSAT_TOSEFET)
                    ? e.GIRSAT_TOSEFET.trim()
                    : '0';
                if (tvPre == '0' || tvPre == '') {
                    branchesWithInitialInChunk.add(chunkKeyPre);
                    break;
                }
            }
        }

        List<Addition__c> additionsToInsert = new List<Addition__c>();
        for (SObject s : scope) {
            Policy_Staging__c stg = (Policy_Staging__c) s;
            ProdukziaWrapper.PolicyPayload policy = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
                stg.Policy_Json__c,
                ProdukziaWrapper.PolicyPayload.class
            );

            String householdId = (policy.YeshutLakoach != null &&
                String.isNotBlank(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH))
                ? policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                : (policy.YeshutMevutach != null
                      ? policy.YeshutMevutach.MISPAR_ZIHUY_LAKOACH
                      : null);
            if (String.isBlank(householdId)) {
                continue;
            }

            String fullKey = elementaryUniqueKey(policy, householdId);
            Id epId = epIdByFullKey.get(fullKey); // merged: inserts + updates
            if (epId == null) {
                continue; // EP missing / insert failed / skipped earlier
            }
            String branch = branchToken(policy);

            // SF-before-Lambda fallback: synthesize one entry from top-level
            // fields when the Lambda hasn't started emitting endorsements[] yet.
            // BUG 1a — capture whether this payload carried REAL per-endorsement
            // data BEFORE the synthesis reassigns `entries`. A synthesized
            // fallback row is the collapsed CURRENT state of a single row, not a
            // true endorsement-without-base, so the base-missing check below is
            // applied ONLY when real endorsements[] were present.
            Boolean hadRealEndorsements = (policy.endorsements != null &&
            !policy.endorsements.isEmpty());
            List<ProdukziaWrapper.Endorsement> entries = policy.endorsements;
            if (entries == null || entries.isEmpty()) {
                ProdukziaWrapper.Endorsement syn = new ProdukziaWrapper.Endorsement();
                syn.GIRSAT_TOSEFET = policy.GIRSAT_TOSEFET;
                syn.PREMIUM = policy.PREMIUM;
                syn.NET_PREMIUM = policy.NET_PREMIUM;
                syn.TAX = policy.TAX;
                syn.STAMP_DUTY = policy.STAMP_DUTY;
                syn.ADDITIONAL = policy.ADDITIONAL;
                syn.COMMISSION = policy.COMMISSION;
                syn.FIRE_LEVY = policy.FIRE_LEVY;
                syn.TAARICH_PRODUKZIA = policy.TAARICH_PRODUKZIA;
                syn.TAARICH_TCHILAT_KISUY = policy.TAARICH_TCHILAT_KISUY;
                syn.STATUS_POLISA_O_CHESHBON = policy.STATUS_POLISA_O_CHESHBON;
                syn.MISPAR_HESBON = policy.MISPAR_HESBON;
                entries = new List<ProdukziaWrapper.Endorsement>{ syn };
            }

            // T10 deterministic EP dates — accumulate HERE (entries finalized,
            // epId known) rather than in the main entry loop below, whose
            // base-missing / idempotency `continue`s would skip rows and corrupt
            // the aggregates. This is still one scan of scope.
            //
            // First_Effective = earliest endorsement TAARICH_PRODUKZIA. Min within
            // this scope; the recompute loop further min's it against the STORED
            // value, so it is order-independent and never moves forward.
            for (ProdukziaWrapper.Endorsement eFe : entries) {
                Date prodD = parseElementaryDate(eFe.TAARICH_PRODUKZIA);
                if (prodD != null) {
                    Date curFe = firstEffectiveByEp.get(epId);
                    if (curFe == null || prodD < curFe) {
                        firstEffectiveByEp.put(epId, prodD);
                    }
                }
            }

            // Effective/Expiration/Insurance_End = the TOP-LEVEL payload trio of
            // the HIGHEST-GIRSAT_TOSEFET row for this EP. version = max endorsement
            // GIRSAT_TOSEFET in this row ('' / '0' = base = 0). Tie-break: max
            // coverage-start (TAARICH_TCHILAT_KISUY); else last seen. The trio moves
            // as a coherent set (one winning row), never per-field max.
            Integer rowMaxVersion = 0;
            Date rowMaxCovStart = null;
            for (ProdukziaWrapper.Endorsement eVer : entries) {
                Integer v;
                if (String.isBlank(eVer.GIRSAT_TOSEFET)) {
                    v = 0;
                } else {
                    try {
                        v = Integer.valueOf(eVer.GIRSAT_TOSEFET.trim());
                    } catch (Exception ex) {
                        v = 0;
                    }
                }
                if (v > rowMaxVersion) {
                    rowMaxVersion = v;
                }
                Date csD = parseElementaryDate(eVer.TAARICH_TCHILAT_KISUY);
                if (
                    csD != null &&
                    (rowMaxCovStart == null ||
                    csD > rowMaxCovStart)
                ) {
                    rowMaxCovStart = csD;
                }
            }
            CurrentDates cand = new CurrentDates();
            cand.version = rowMaxVersion;
            cand.covStart = rowMaxCovStart;
            cand.effective = parseElementaryDate(
                policy.TAARICH_HITZTARFUT_MUTZAR
            );
            cand.expiration = parseElementaryDate(policy.TAARICH_ZMAN_PIRAON);
            cand.insuranceEnd = parseElementaryDate(policy.TAARICH_TOM_KISUY);
            CurrentDates existing = currentDatesByEp.get(epId);
            Boolean candWins;
            if (existing == null) {
                candWins = true;
            } else if (cand.version > existing.version) {
                candWins = true;
            } else if (cand.version < existing.version) {
                candWins = false;
            } else {
                // equal version — later coverage-start wins; null-safe; ties /
                // incomparable nulls fall through to last-seen (cand wins).
                if (
                    cand.covStart != null &&
                    existing.covStart != null &&
                    cand.covStart < existing.covStart
                ) {
                    candWins = false;
                } else {
                    candWins = true;
                }
            }
            if (candWins) {
                currentDatesByEp.put(epId, cand);
            }

            String covKey = epId + '|' + branch;
            Boolean singleKisui = (coverageCountByEpBranch.get(covKey) == 1);
            Id affectedCov = singleKisui
                ? singleCoverageIdByEpBranch.get(covKey)
                : null;

            // Task 9 input: carrier mode + inception. Missing AGGREGATION_MODE
            // (Lambda-absent) is treated as 'delta'.
            String mode = String.isNotBlank(policy.AGGREGATION_MODE)
                ? policy.AGGREGATION_MODE
                : 'delta';
            modeByEpBranch.put(covKey, mode);

            // Base-missing typed error: a tosefet>0 entry with NO Initial in this
            // file AND no existing EP+coverage in the org for this branch.
            // BUG 1b — read the chunk-wide pre-pass (a base present ANYWHERE in
            // the chunk for this policy+branch counts), not just this row's
            // entries.
            String chunkKey =
                elementaryUniqueKey(policy, householdId) +
                '|' +
                branch;
            Boolean fileHasInitial = branchesWithInitialInChunk.contains(
                chunkKey
            );
            Boolean orgHasBase =
                existingBranchesByEp.containsKey(epId) &&
                existingBranchesByEp.get(epId).contains(branch);

            // BUG 3 (orphan re-upload double-count) — DE-FACTO BASE gate.
            // An endorsement-only row (tosefet>0, no in-file Initial, no org base)
            // that NEVERTHELESS fully accounts for the policy's premium is, in
            // practice, the policy's whole base for this branch: createPolicy
            // already stamped Premium_Amount__c from this same row's top-level
            // PREMIUM. On a FRESH upload the base-missing guard fails it (no
            // ledger) and the createPolicy premium stands as an ORPHAN EP (premium
            // set, zero ledger). On a RE-UPLOAD that orphan is now (a) pre-upload
            // with zero ledger -> brownfield-seeded = its premium, AND (b) its
            // branch now exists in the org -> orgHasBase flips true -> the SAME
            // endorsement materializes as a real Addition -> seed + delta =
            // DOUBLE-COUNT.
            //
            // Org state at re-upload cannot distinguish this orphan from a genuine
            // legacy-brownfield EP (identical snapshot: pre-upload, premium set,
            // zero ledger, prior coverage, receives an Addition). The only true
            // discriminator is provenance — was the premium PRODUCED BY this very
            // endorsement? — and that provenance is not in org state at re-upload.
            // So we record it AT UPLOAD-1: when this row's endorsement deltas SUM
            // EXACTLY to the createPolicy-stamped premium (policy.PREMIUM), the row
            // IS the base. Materialize it as a normal ledger row (at its REAL
            // tosefet, so the epId|branch|tv idempotency key matches on re-upload)
            // and SUPPRESS the base-missing error. recompute(Σ deltas) then equals
            // createPolicy's premium BY CONSTRUCTION -> upload-1 premium unchanged;
            // re-upload skips the row (existingLedgerKeys) and the seed
            // (epIdsWithExistingLedger) -> idempotent, no double-count.
            //
            // A PARTIAL base-missing (createPolicy stamped the FULL premium, but
            // the file carries only a t5/+100 delta whose t0 base is genuinely
            // absent) does NOT satisfy the sum -> the gate fails -> the typed error
            // STILL fires and NO row is created -> recompute stays skipped and the
            // full createPolicy premium is preserved. That data-quality signal is
            // exactly what must survive, so the gate is intentionally narrow.
            Boolean defactoBase = false;
            if (
                hadRealEndorsements &&
                !fileHasInitial &&
                !orgHasBase &&
                String.isNotBlank(policy.PREMIUM)
            ) {
                Decimal stampedPremium = null;
                try {
                    stampedPremium = Decimal.valueOf(policy.PREMIUM.trim());
                } catch (Exception ex) {
                    stampedPremium = null;
                }
                if (stampedPremium != null) {
                    Decimal entrySum = 0;
                    Boolean anyParsed = false;
                    for (ProdukziaWrapper.Endorsement e2 : entries) {
                        if (String.isNotBlank(e2.PREMIUM)) {
                            try {
                                entrySum += Decimal.valueOf(e2.PREMIUM.trim());
                                anyParsed = true;
                            } catch (Exception ex2) {
                                // unparseable delta -> not a clean de-facto base
                            }
                        }
                    }
                    // Equal sums => the endorsement(s) ARE the base. Materialize.
                    defactoBase = (anyParsed && entrySum == stampedPremium);
                }
            }

            for (ProdukziaWrapper.Endorsement e : entries) {
                String tv = String.isNotBlank(e.GIRSAT_TOSEFET)
                    ? e.GIRSAT_TOSEFET.trim()
                    : '0';
                // BUG 1a — only fire base-missing when this payload carried REAL
                // endorsements[]; a synthesized fallback row is the current state,
                // never a true endorsement-without-base.
                // BUG 3 — and NOT when this row is a de-facto base (its deltas sum
                // to the stamped premium): materialize it instead of erroring.
                if (
                    hadRealEndorsements &&
                    (tv != '0' &&
                    tv != '') &&
                    !fileHasInitial &&
                    !orgHasBase &&
                    !defactoBase
                ) {
                    Input_From_External_System__c err = new Input_From_External_System__c();
                    if (String.isNotBlank(loadId)) {
                        err.Load_Identifier_Lookup__c = loadId;
                    }
                    err.Failed__c = true;
                    err.Error__c =
                        'base policy is missing: ' +
                        policy.MISPAR_POLISA_NAKI +
                        ' branch ' +
                        branch +
                        ' tosefet ' +
                        tv;
                    if (policy.MISPAR_POLISA_NAKI != null) {
                        err.Policy_Number__c = policy.MISPAR_POLISA_NAKI;
                    }
                    inputsToInsert.add(err);
                    continue;
                }

                String key = epId + '|' + branch + '|' + tv;
                if (existingLedgerKeys.contains(key)) {
                    continue; // idempotent no-op
                }
                existingLedgerKeys.add(key); // guard same-chunk dupes too

                Addition__c ledgerRow = elementaryBuilder.createAddition(
                    e,
                    epId,
                    affectedCov,
                    branch
                );
                additionsToInsert.add(ledgerRow);

                // Inception RULE: earliest Initial Start_Date; if no Initial seen
                // for this EP, the earliest start among non-Initial rows. Read
                // off the row createAddition already parsed — no re-parse.
                Date startD = ledgerRow.Start_Date__c;
                if (startD != null) {
                    Boolean isInitial = (ledgerRow.Addition_Type__c ==
                    'Initial');
                    Date cur = inceptionByEp.get(epId);
                    Boolean curIsInitial = inceptionInitialSeen.contains(epId);
                    if (isInitial) {
                        if (!curIsInitial || cur == null || startD < cur) {
                            inceptionByEp.put(epId, startD);
                        }
                        inceptionInitialSeen.add(epId);
                    } else if (
                        !curIsInitial &&
                        (cur == null ||
                        startD < cur) &&
                        !preBatchExistingEpIds.contains(epId)
                    ) {
                        // BUG 2 — never move inception FORWARD on an EP that
                        // existed pre-batch when this upload carries NO Initial
                        // for it. A non-Initial endorsement's Start_Date is NOT a
                        // true inception; for a pre-existing EP it would push
                        // Insurance_Start_Date__c past the legacy inception (the
                        // brownfield seed carries no Start_Date). Capture
                        // non-Initial inception ONLY for EPs newly created this
                        // batch; pre-existing EPs keep their stored value (the
                        // recompute write below is skipped when inceptionByEp is
                        // null). An Initial (above) still wins unconditionally.
                        inceptionByEp.put(epId, startD);
                    }
                }
            }
        }
        return additionsToInsert;
    }

    global void finish(Database.BatchableContext bc) {
        try {
            if (Test.isRunningTest() && throwInFinishForTest) {
                throw new PoliciesBatchProcessorException(
                    'Forced finish() failure for test'
                );
            }
            List<Load_Identifier__c> loadIdentifiers = [
                SELECT Id, File_Name__c, Event_File_Content__c, Load_Status__c
                FROM Load_Identifier__c
                WHERE Id = :loadId
            ];

            // Status='Complete' is now set per-chunk by markStagingComplete()
            // at the end of each handle* success path. We only need the count
            // here for the user-facing notification.
            Integer stagingCount = [
                SELECT COUNT()
                FROM Policy_Staging__c
                WHERE Payload_ID__c = :payloadId
            ];

            System.Debug('staging Size: ' + stagingCount);

            if (!loadIdentifiers.isEmpty()) {
                Load_Identifier__c loadIdentifier = loadIdentifiers[0];

                // If an upstream catch (handleNotMain's persistence sink, etc.)
                // already marked this batch Failed, do NOT overwrite with
                // Completed/Completed with errors — the failure must persist
                // on the user-facing record. Also skip the success notification
                // since a "succeeded" message after a "Failed" status would be
                // contradictory.
                if (loadIdentifier.Load_Status__c == 'Failed') {
                    // Don't strand the upload: release the Elementary
                    // serialization claim and surface any late chunks still
                    // 'Processing' (never swept by this Failed batch) as Failed,
                    // instead of leaving them silently pinned with a stamped
                    // claim. No re-launch — a terminal failure must not spawn a
                    // poison chain.
                    releaseElementaryClaimOnFailure();
                    return;
                }

                // PFS-400: 'Completed with errors' when the existing
                // null-Household guards produced failed Input_From_External_System
                // rows during this batch. Cross-customer collisions resolved
                // by INSERT are NOT errors (Customer B got their record).
                Integer failedInputs = [
                    SELECT COUNT()
                    FROM Input_From_External_System__c
                    WHERE
                        Load_Identifier_Lookup__c = :loadId
                        AND Failed__c = TRUE
                ];
                loadIdentifier.Load_Status__c = (failedInputs > 0)
                    ? 'Completed with errors'
                    : 'Completed';

                // PFS-400: append cross-customer collision audit log
                if (!pfs400CollisionLog.isEmpty()) {
                    String header =
                        '=== PFS-400 Collision Resolution Log ===\n' +
                        'Batch: ' +
                        loadIdentifier.Id +
                        ' | Total rows: ' +
                        pfs400TotalRows +
                        ' | Cross-household divergences resolved by INSERT: ' +
                        pfs400DivergenceRows +
                        '\n\n';
                    String body = String.join(pfs400CollisionLog, '\n');
                    String prev = loadIdentifier.Event_File_Content__c;
                    loadIdentifier.Event_File_Content__c =
                        (prev == null ? '' : prev + '\n\n') +
                        header +
                        body;
                }

                update loadIdentifier;

                // Elementary serialized-batch chain: sweep stragglers.
                // start() snapshotted the Processing/Elementary rows that
                // existed when this batch began. Chunks that the Lambda POSTed
                // AFTER that snapshot were staged (Processing) but never picked
                // up. Re-scan and chain a fresh LID-scoped batch for them so the
                // whole upload is processed by a single serialized lineage; when
                // none remain, release the claim so a later re-upload of the
                // same LID can launch again.
                // Termination: every row execute() touches leaves 'Processing'
                // (success/skip -> 'Complete' via markStagingComplete, throw ->
                // 'Failed' via the execute() catch), so the Processing/Elementary
                // count strictly decreases. The re-launch is additionally gated
                // on elementaryRowsCompleted > 0 (forward progress) so a wedged
                // run that advanced nothing cannot spawn an infinite chain.
                if (isElementary == true) {
                    handleElementaryStragglers();
                }

                Integer num = stagingCount;
                pub.publishNotification(
                    loadIdentifier.File_Name__c +
                        'אצווה של פוליסות מטעינה ידנית נכנסה למערכת בהצלחה - כמות פוליסות: ' +
                        num,
                    loadId,
                    null,
                    null
                );
                return;
            }

            pub.publishNotification(
                'לא קיים במערכת לוג עם המזהה שהגיעה בבקשה: ' + loadId,
                UserInfo.getUserId(),
                null,
                null
            );
        } catch (Exception e) {
            // Persist the failure so the Load_Identifier__c surfaces in
            // record views / list views / SOQL instead of sitting in
            // 'Processing' forever. The original picklist incident
            // (May 2026) was hidden here for weeks because this catch
            // only called System.debug.
            String detail =
                'finish() failure for Load_Identifier ' +
                loadId +
                ' | type=' +
                e.getTypeName() +
                ' | msg=' +
                e.getMessage() +
                ' | stack=' +
                e.getStackTraceString();
            // Cap before writing to Event_File_Content__c (LongTextArea, 131072 chars).
            // Pathological stack traces would otherwise trigger STRING_TOO_LONG
            // inside the nested update, which the nested catch swallows — silently
            // skipping the persistence. 131000 leaves a few hundred chars of headroom.
            if (detail != null && detail.length() > 131000) {
                detail = detail.left(131000);
            }
            System.debug(LoggingLevel.ERROR, detail);

            try {
                Load_Identifier__c failed = new Load_Identifier__c(
                    Id = loadId,
                    Load_Status__c = 'Failed',
                    Event_File_Content__c = detail
                );
                update failed;
            } catch (Exception nested) {
                System.debug(
                    LoggingLevel.ERROR,
                    'Failed to mark Load_Identifier failed: ' +
                    nested.getMessage()
                );
            }

            // Release the Elementary serialization claim (and Fail any late
            // 'Processing' chunks) so a finish()-level failure — e.g. a
            // flex-queue LimitException from the chained executeBatch — cannot
            // permanently pin the Load_Identifier or silently strand rows.
            releaseElementaryClaimOnFailure();

            try {
                pub.publishNotification(
                    'שגיאה בעדכון סטטוס הטעינה: ' + trim255(e.getMessage()),
                    loadId,
                    null,
                    null
                );
            } catch (Exception notifyEx) {
                // The Load_Identifier__c is already persisted as Failed above;
                // a publisher failure here (governor limits, channel auth, etc.)
                // should not escape finish() and turn the Apex Job red for an
                // unrelated reason. Log and continue.
                System.debug(
                    LoggingLevel.ERROR,
                    'finish() publishNotification failed (Load_Identifier ' +
                        loadId +
                        ' was already persisted as Failed): ' +
                        notifyEx.getMessage()
                );
            }
        }
    }

    // Elementary serialized-batch chain helper (called only from finish() on
    // the Elementary path). Counts staging rows for this Load_Identifier still
    // in 'Processing' (late chunks the Lambda POSTed after start()'s snapshot).
    // If any remain AND this run made forward progress, chain one fresh
    // LID-scoped Elementary batch and re-stamp Elementary_Batch_Job_Id__c under
    // a FOR UPDATE lock. Otherwise release the claim (clear the field) so the
    // LID is free for a future re-upload. The lock keeps the
    // re-stamp/clear atomic against any concurrent same-LID callback.
    // @TestVisible so the re-launch-vs-clear decision and the forward-progress
    // guard can be tested directly (the real finish()->chain path doesn't
    // execute the chained batch in test context).
    @TestVisible
    private void handleElementaryStragglers() {
        // Lock the LID row FIRST, then COUNT under the lock. A concurrent
        // same-LID callback either committed its staged rows before we took the
        // lock (this COUNT sees them -> we re-launch) or is blocked on the lock
        // and will observe our stamped/cleared claim afterwards. Counting before
        // locking would let a late callback commit rows in the gap and then get
        // stranded when we clear the claim on a stale remaining = 0.
        List<Load_Identifier__c> locked = [
            SELECT Id, Elementary_Batch_Job_Id__c
            FROM Load_Identifier__c
            WHERE Id = :loadId
            FOR UPDATE
        ];
        if (locked.isEmpty()) {
            return;
        }
        Load_Identifier__c lid = locked[0];

        Integer remaining = [
            SELECT COUNT()
            FROM Policy_Staging__c
            WHERE
                Load_Identifier__c = :loadId
                AND Status__c = 'Processing'
                AND Source__c = 'Elementary'
        ];

        // Re-launch only when there is work left AND this run actually advanced
        // (a 0-progress run would otherwise loop forever on a poison batch).
        if (remaining > 0 && elementaryRowsCompleted > 0) {
            PoliciesBatchProcessor next = new PoliciesBatchProcessor(
                true, // isMain
                true, // isElementary
                new Set<String>(), // LID-scoped start() ignores payloadsIds
                payloadId,
                loadId,
                carrier
            );
            Id nextJobId = Database.executeBatch(next, 5);
            lid.Elementary_Batch_Job_Id__c = String.valueOf(nextJobId);
            update lid;
        } else {
            // Nothing left (or no forward progress) — release the claim so a
            // later re-upload of this Load_Identifier can launch a new batch.
            lid.Elementary_Batch_Job_Id__c = null;
            update lid;
        }
    }

    // Failure-path cleanup for the Elementary serialized-batch lifecycle. Called
    // from finish() whenever the Load_Identifier is (or becomes) 'Failed' — both
    // the upstream-Failed short-circuit and the finish() catch. Without this, a
    // Failed batch returns before handleElementaryStragglers(), leaving the
    // Elementary_Batch_Job_Id__c claim stamped forever (permanently pinning the
    // LID so no later callback can launch) and any late chunks still 'Processing'
    // silently stranded (never swept, never marked Failed). This releases the
    // claim and surfaces those rows as Failed. It does NOT re-launch — a terminal
    // failure must not spawn a poison chain. Self-contained try/catch so it can
    // run safely inside finish()'s own catch.
    @TestVisible
    private void releaseElementaryClaimOnFailure() {
        if (isElementary != true) {
            return;
        }
        try {
            // Lock the LID so the claim-release is atomic against a concurrent
            // same-LID callback's claim-check.
            List<Load_Identifier__c> locked = [
                SELECT Id, Elementary_Batch_Job_Id__c
                FROM Load_Identifier__c
                WHERE Id = :loadId
                FOR UPDATE
            ];
            List<Policy_Staging__c> stuck = [
                SELECT Id
                FROM Policy_Staging__c
                WHERE
                    Load_Identifier__c = :loadId
                    AND Status__c = 'Processing'
                    AND Source__c = 'Elementary'
            ];
            for (Policy_Staging__c s : stuck) {
                s.Status__c = 'Failed';
            }
            if (!stuck.isEmpty()) {
                Database.update(stuck, false);
            }
            if (!locked.isEmpty()) {
                locked[0].Elementary_Batch_Job_Id__c = null;
                update locked[0];
            }
        } catch (Exception relEx) {
            System.debug(
                LoggingLevel.ERROR,
                'releaseElementaryClaimOnFailure failed for ' +
                    loadId +
                    ': ' +
                    relEx.getMessage()
            );
        }
    }

    // Marks only this chunk's staging rows Complete, after its inserts ran.
    // finish() no longer does a blanket sweep, so rows whose execute() threw
    // stay Processing instead of being falsely flipped to Complete.
    private void markStagingComplete(SObject[] scope) {
        if (scope == null || scope.isEmpty()) {
            return;
        }
        List<Policy_Staging__c> toComplete = new List<Policy_Staging__c>();
        for (SObject s : scope) {
            Policy_Staging__c stag = (Policy_Staging__c) s;
            if (stag.Id != null) {
                toComplete.add(
                    new Policy_Staging__c(Id = stag.Id, Status__c = 'Complete')
                );
            }
        }
        if (!toComplete.isEmpty()) {
            Database.update(toComplete, false);
            // Forward progress: these rows left 'Processing'. Lets the
            // Elementary finish() re-scan safely re-launch only when work
            // actually advanced (see finish()).
            elementaryRowsCompleted += toComplete.size();
        }
    }

    private void handleInsert(List<SObject> records, String recordType) {
        if (!records.isEmpty()) {
            // Use a Set to ensure uniqueness for insert
            Set<SObject> uniqueRecordsSet = new Set<SObject>();
            uniqueRecordsSet.addAll(records); // Automatically removes duplicate references

            // Convert Set back to List
            List<SObject> uniqueRecords = new List<SObject>(uniqueRecordsSet);
            if (!uniqueRecords.isEmpty()) {
                Database.SaveResult[] results = Database.insert(
                    uniqueRecords,
                    false
                );
                processErrors(results, uniqueRecords, recordType, 'Insert');
            }
        }
    }

    // Upsert by an external-ID field. Used for Account / Contact in Phase C so
    // two parallel batch chunks racing to create the same Household/Insured
    // (e.g. Migdal Life ships LIFE.MBT + LIFEHLTH.MBT with the same person in
    // both) collapse into one record instead of one chunk's insert tripping
    // the unique external-ID index on the other chunk's just-committed row.
    // Also bypasses the org-level standard Duplicate Rule (fuzzy name/email)
    // since the package's own dedup — Phase B SOQL + newAccountsMap — is the
    // source of truth for bulk ingestion. Without AllowSave=true the rule's
    // alertText (literally "Duplicate Alert") lands on the Input row even
    // when the rule's actionOnInsert is "Allow".
    //
    // Race retry: Database.upsert's match-then-write is not atomic across
    // transactions. When two parallel batches both see no existing row at
    // their match-step and both decide INSERT, the second insert hits
    // UNIQUE_VALUE_VIOLATION (StatusCode.DUPLICATE_VALUE) on the unique
    // external-ID index. By the time we observe that failure the winning
    // transaction is committed, so a re-query resolves its Id and we
    // promote the loser to a plain Database.update. One retry is enough:
    // once the winner is visible to a fresh SOQL, subsequent updates do
    // not race. Idempotency assumption: both racing batches deserialize
    // the same Lambda-emitted JSON for the same MISPAR_ZIHUY_LAKOACH, so
    // their built Account/Contact fields converge — the loser's update
    // is effectively a no-op. If divergent YeshutLakoach data ever lands
    // in the same upload for one insured, the loser will silently
    // overwrite the winner's fields. See documents/produkzia_brute_force/
    // produkzia-reports/PHASE-C-RACE-HANDOFF.md.
    private void handleUpsertByExternalId(
        List<SObject> records,
        Schema.SObjectField externalIdField,
        String recordType
    ) {
        if (records.isEmpty()) {
            return;
        }

        Set<SObject> uniqueRecordsSet = new Set<SObject>();
        uniqueRecordsSet.addAll(records);
        List<SObject> uniqueRecords = new List<SObject>(uniqueRecordsSet);

        if (uniqueRecords.isEmpty()) {
            return;
        }

        Database.DMLOptions opts = new Database.DMLOptions();
        opts.DuplicateRuleHeader.AllowSave = true;
        for (SObject so : uniqueRecords) {
            so.setOptions(opts);
        }

        Database.UpsertResult[] results = Database.upsert(
            uniqueRecords,
            externalIdField,
            false
        );

        Set<Integer> resolvedIndices = retryUniqueValueViolations(
            uniqueRecords,
            externalIdField,
            results,
            opts,
            recordType
        );

        processUpsertErrors(results, recordType, resolvedIndices);
    }

    // For each result that failed with StatusCode.DUPLICATE_VALUE (the
    // parallel-batch race), re-query the now-committed record by external
    // ID, set Id on the colliding record, and Database.update it. Any
    // other failure mode (validation rule, FLS, hard duplicate-rule block)
    // falls through to processUpsertErrors unchanged.
    //
    // Returns the set of indices in `results` whose error has been
    // resolved (either successfully updated, or replaced with a logged
    // retry-failure Input row) and should be skipped by the caller.
    private Set<Integer> retryUniqueValueViolations(
        List<SObject> uniqueRecords,
        Schema.SObjectField externalIdField,
        Database.UpsertResult[] results,
        Database.DMLOptions opts,
        String recordType
    ) {
        Set<Integer> resolvedIndices = new Set<Integer>();
        List<SObject> retryRecords = new List<SObject>();
        List<Integer> retryIndices = new List<Integer>();
        Set<String> retryExtIds = new Set<String>();

        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                continue;
            }
            Boolean isUniqueViolation = false;
            for (Database.Error err : results[i].getErrors()) {
                if (err.getStatusCode() == StatusCode.DUPLICATE_VALUE) {
                    isUniqueViolation = true;
                    break;
                }
            }
            if (!isUniqueViolation) {
                continue;
            }
            String extId = (String) uniqueRecords[i].get(externalIdField);
            if (String.isBlank(extId)) {
                continue;
            }
            retryRecords.add(uniqueRecords[i]);
            retryIndices.add(i);
            retryExtIds.add(extId);
        }

        if (retryRecords.isEmpty()) {
            return resolvedIndices;
        }

        Schema.DescribeFieldResult fieldDesc = externalIdField.getDescribe();
        String objName = fieldDesc.getSObjectType().getDescribe().getName();
        String fieldName = fieldDesc.getName();
        String query =
            'SELECT Id, ' +
            fieldName +
            ' FROM ' +
            objName +
            ' WHERE ' +
            fieldName +
            ' IN :retryExtIds';
        Map<String, Id> idByExtId = new Map<String, Id>();
        for (SObject existing : Database.query(query)) {
            String key = (String) existing.get(externalIdField);
            if (String.isNotBlank(key)) {
                idByExtId.put(key, (Id) existing.get('Id'));
            }
        }

        List<SObject> updateBatch = new List<SObject>();
        List<Integer> updateBatchIndices = new List<Integer>();
        for (Integer j = 0; j < retryRecords.size(); j++) {
            String extId = (String) retryRecords[j].get(externalIdField);
            Id existingId = idByExtId.get(extId);
            if (existingId == null) {
                // Couldn't find the winner — likely caller has different
                // unique constraint than externalIdField. Leave original
                // error in place.
                continue;
            }
            retryRecords[j].put('Id', existingId);
            retryRecords[j].setOptions(opts);
            updateBatch.add(retryRecords[j]);
            updateBatchIndices.add(retryIndices[j]);
        }

        if (updateBatch.isEmpty()) {
            return resolvedIndices;
        }

        Database.SaveResult[] updateResults = Database.update(
            updateBatch,
            false
        );
        List<Input_From_External_System__c> retryFailedInputs = new List<Input_From_External_System__c>();
        for (Integer k = 0; k < updateResults.size(); k++) {
            resolvedIndices.add(updateBatchIndices[k]);
            if (updateResults[k].isSuccess()) {
                continue;
            }
            for (Database.Error err : updateResults[k].getErrors()) {
                Input_From_External_System__c input = new Input_From_External_System__c();
                input.Load_Identifier_Lookup__c = loadId;
                input.Failed__c = true;
                input.Error__c =
                    'Race retry update failed for ' +
                    recordType +
                    ': ' +
                    err.getMessage();
                retryFailedInputs.add(input);
                System.debug(
                    'Race retry update failed for ' +
                        recordType +
                        ': ' +
                        err.getMessage()
                );
            }
        }
        if (!retryFailedInputs.isEmpty()) {
            Database.insert(retryFailedInputs, false);
        }

        return resolvedIndices;
    }

    // Same shape as processErrors but for Database.UpsertResult[]. Failed
    // upserts get one Input_From_External_System__c row each, matching the
    // existing insert/update error-sink convention. Indices in
    // `resolvedIndices` were handled by retryUniqueValueViolations and
    // must be skipped here to avoid double-logging the original race
    // failure.
    private void processUpsertErrors(
        Database.UpsertResult[] results,
        String recordType,
        Set<Integer> resolvedIndices
    ) {
        List<Input_From_External_System__c> failedInputs = new List<Input_From_External_System__c>();
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                continue;
            }
            if (resolvedIndices != null && resolvedIndices.contains(i)) {
                continue;
            }
            for (Database.Error err : results[i].getErrors()) {
                Input_From_External_System__c input = new Input_From_External_System__c();
                input.Load_Identifier_Lookup__c = loadId;
                input.Failed__c = true;
                input.Error__c = err.getMessage();
                failedInputs.add(input);
                System.debug(
                    'Error in Upsert ' + recordType + ': ' + err.getMessage()
                );
            }
        }
        if (!failedInputs.isEmpty()) {
            Database.insert(failedInputs, false);
        }
    }

    // Lookup maps for existing Account/Contact must be indexed by BOTH
    // National_ID__c and Batch_External_ID__c. The Phase B SOQL fetches
    // matches on either field, but historically the map was keyed only by
    // National_ID__c — meaning an existing record with Batch_External_ID__c
    // populated but National_ID__c null was invisible to Phase C's lookup,
    // Phase C would synthesize a "new" one, and the now-upsert path would
    // silently overwrite the existing record's fields. Dual-key lookup
    // closes that hole.
    private static void putAccountByKey(
        Map<String, Account> target,
        Account acc
    ) {
        if (acc == null) {
            return;
        }
        if (String.isNotBlank(acc.National_ID__c)) {
            target.put(acc.National_ID__c, acc);
            String padded = MislakaWrapper.normalizeNationalId(acc.National_ID__c);
            if (padded != acc.National_ID__c) {
                target.put(padded, acc);
            }
        }
        if (String.isNotBlank(acc.Batch_External_ID__c)) {
            target.put(acc.Batch_External_ID__c, acc);
            String padded = MislakaWrapper.normalizeNationalId(acc.Batch_External_ID__c);
            if (padded != acc.Batch_External_ID__c) {
                target.put(padded, acc);
            }
        }
    }

    private static void putContactByKey(
        Map<String, Contact> target,
        Contact con
    ) {
        if (con == null) {
            return;
        }
        if (String.isNotBlank(con.National_ID__c)) {
            target.put(con.National_ID__c, con);
            String padded = MislakaWrapper.normalizeNationalId(con.National_ID__c);
            if (padded != con.National_ID__c) {
                target.put(padded, con);
            }
        }
        if (String.isNotBlank(con.Batch_External_ID__c)) {
            target.put(con.Batch_External_ID__c, con);
            String padded = MislakaWrapper.normalizeNationalId(con.Batch_External_ID__c);
            if (padded != con.Batch_External_ID__c) {
                target.put(padded, con);
            }
        }
    }

    // Handle Bulk Delete
    private void handleDelete(List<SObject> records) {
        if (!records.isEmpty()) {
            System.Debug(
                'deleting records of size: ' + records.size() + '....'
            );

            // Use a Set to ensure uniqueness for delete
            Set<SObject> uniqueRecordsSet = new Set<SObject>();
            uniqueRecordsSet.addAll(records); // Removes duplicate references

            List<SObject> uniqueRecords = new List<SObject>(uniqueRecordsSet);

            System.debug(
                'Total records before deduplication: ' + records.size()
            );
            System.debug(
                'Total records after deduplication: ' + uniqueRecords.size()
            );

            if (!uniqueRecords.isEmpty()) {
                Database.DeleteResult[] results = Database.delete(
                    uniqueRecords,
                    false // allOrNone = false
                );
                processErrorsDelete(
                    results,
                    uniqueRecords,
                    'UnknownTypeInDelete',
                    'Delete'
                );
            }
        }
    }

    // Handle Bulk Update
    private void handleUpdate(List<SObject> records, String recordType) {
        if (!records.isEmpty()) {
            // Use a Set to ensure uniqueness for insert
            Set<SObject> uniqueRecordsSet = new Set<SObject>();
            uniqueRecordsSet.addAll(records); // Automatically removes duplicate references

            // Convert Set back to List
            List<SObject> uniqueRecords = new List<SObject>(uniqueRecordsSet);

            System.debug(
                'Total records before deduplication: ' + records.size()
            );
            System.debug(
                'Total records after deduplication: ' + uniqueRecords.size()
            );

            if (!uniqueRecords.isEmpty()) {
                Database.SaveResult[] results = Database.update(
                    uniqueRecords,
                    false
                );
                processErrors(results, uniqueRecords, recordType, 'Update');
            }
        }
    }

    // Process Errors from DML Operations
    private void processErrors(
        Database.SaveResult[] results,
        List<SObject> records,
        String recordType,
        String operation
    ) {
        List<SObject> failedRecords = new List<SObject>();
        List<Input_From_External_System__c> failedInputs = new List<SObject>();
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                failedRecords.add(records[i]);
                for (Database.Error err : results[i].getErrors()) {
                    Id inputRecordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
                        .get('Prat')
                        .getRecordTypeId();

                    Input_From_External_System__c input = new Input_From_External_System__c();
                    input.Load_Identifier_Lookup__c = loadId;
                    input.Failed__c = true;
                    input.Error__c = err.getMessage();
                    failedInputs.add(input);
                    System.debug(
                        'Error in ' +
                            operation +
                            ' ' +
                            recordType +
                            ': ' +
                            err.getMessage()
                    );
                }
            }
        }

        if (!failedRecords.isEmpty()) {
            System.debug('failedRecords: ' + failedRecords);
        }

        if (!failedInputs.isEmpty()) {
            Database.insert(failedInputs, false);
        }
    }

    // Process Errors from DML Operations
    private void processErrorsDelete(
        Database.DeleteResult[] results,
        List<SObject> records,
        String recordType,
        String operation
    ) {
        List<SObject> failedRecords = new List<SObject>();
        List<Input_From_External_System__c> failedInputs = new List<SObject>();
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                failedRecords.add(records[i]);
                for (Database.Error err : results[i].getErrors()) {
                    // ENTITY_IS_DELETED means the record (or its parent) was
                    // already deleted by a concurrent operation. The net result
                    // is what we wanted — the child is gone — so treat this as
                    // a no-op rather than a failure. Logging it as Failed__c=true
                    // incorrectly marks the LID 'Completed with errors'.
                    if (err.getStatusCode() == StatusCode.ENTITY_IS_DELETED) {
                        System.debug(
                            'Skipping ENTITY_IS_DELETED for ' +
                                recordType +
                                ' (already deleted by concurrent operation)'
                        );
                        continue;
                    }

                    Id inputRecordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
                        .get('Prat')
                        .getRecordTypeId();

                    Input_From_External_System__c input = new Input_From_External_System__c();
                    input.Load_Identifier_Lookup__c = loadId;
                    input.Failed__c = true;
                    input.Error__c =
                        'recordType: ' +
                        recordType +
                        '\noperation: ' +
                        operation +
                        '\nerror: ' +
                        err.getMessage();
                    failedInputs.add(input);
                    System.debug(
                        'Error in ' +
                            operation +
                            ' ' +
                            recordType +
                            ': ' +
                            err.getMessage()
                    );
                }
            }
        }

        if (!failedRecords.isEmpty()) {
            System.debug('failedRecords: ' + failedRecords);
        }

        if (!failedInputs.isEmpty()) {
            Database.insert(failedInputs, false);
        }
    }

    public static String trim255(String val) {
        if (val == null)
            return '';
        return val != null && val.length() > 255 ? val.substring(0, 255) : val;
    }

    // PFS-400: does this existing Life_Policy record belong to the inbound row's
    // customer? Compares against the resolved Household Account Id when
    // available (post-DML refresh) and falls back to National_ID matching
    // (pre-DML phase, e.g. handleNotMain where acc.Id may still be null).
    @TestVisible
    private static Boolean lifePolicyBelongsToCustomer(
        Life_Policy__c existingPolicy,
        Account acc,
        String inboundNationalId
    ) {
        if (existingPolicy == null) {
            return false;
        }
        if (
            acc != null &&
            acc.Id != null &&
            existingPolicy.Household__c == acc.Id
        ) {
            return true;
        }
        if (String.isNotBlank(inboundNationalId)) {
            String existingHouseholdNationalId = (existingPolicy.Household__r !=
                null)
                ? existingPolicy.Household__r.National_ID__c
                : null;
            if (existingHouseholdNationalId == inboundNationalId) {
                return true;
            }
            String existingInsuredNationalId = (existingPolicy.Insured_Person__r !=
                null)
                ? existingPolicy.Insured_Person__r.National_ID__c
                : null;
            if (existingInsuredNationalId == inboundNationalId) {
                return true;
            }
        }
        return false;
    }

    @TestVisible
    private static Boolean elementaryPolicyBelongsToCustomer(
        Elementary_Policy__c existingPolicy,
        Account acc,
        String inboundNationalId
    ) {
        if (existingPolicy == null) {
            return false;
        }
        if (
            acc != null &&
            acc.Id != null &&
            existingPolicy.Household__c == acc.Id
        ) {
            return true;
        }
        if (String.isNotBlank(inboundNationalId)) {
            String existingHouseholdNationalId = (existingPolicy.Household__r !=
                null)
                ? existingPolicy.Household__r.National_ID__c
                : null;
            if (existingHouseholdNationalId == inboundNationalId) {
                return true;
            }
            String existingInsuredNationalId = (existingPolicy.Insured_Person__r !=
                null)
                ? existingPolicy.Insured_Person__r.National_ID__c
                : null;
            if (existingInsuredNationalId == inboundNationalId) {
                return true;
            }
        }
        return false;
    }

    // Task 6: stable dedup key for a Policy_Coverage__c =
    // EP-identity | branch | coverage-code. The coverage code
    // (KOD_NISPACH_KISUY / Code_Coverage_Appendix__c) is the primary
    // discriminator; when it is blank we FALL BACK to the coverage name
    // (SHEM_KISUI_YATZRAN / Name) so two DISTINCT code-less coverages in a
    // multi-Kisui branch are not collapsed onto one key (which would silently
    // drop a real coverage). Used both to seed from existing coverages and to
    // dedup within Phase D.
    private static String coverageDedupKey(
        String epIdentity,
        String branchCode,
        String coverageCode,
        String coverageName
    ) {
        String code = String.isNotBlank(coverageCode)
            ? coverageCode.trim()
            : ('NAME:' +
              (String.isNotBlank(coverageName) ? coverageName.trim() : ''));
        return String.valueOf(epIdentity) +
            '|' +
            String.valueOf(branchCode) +
            '|' +
            code;
    }

    // Fix 2 (Option A — one EP per branch). Canonical branch token for the
    // Elementary dedup key. The deployed parser emits a clean 3-digit
    // HEADER_BRANCH per row; coalesce blank / literal 'null' to the agreed
    // '000' sentinel and trim so the transient (Fix-1 intra-batch) key and the
    // persistent Unique_Policy_Number__c key agree byte-for-byte. Used in
    // Phase A (policyIds), Phase D (composite lookup), the persistent stamp, and
    // Fix-1's newPoliciesMap key.
    private static String branchToken(ProdukziaWrapper.PolicyPayload policy) {
        if (
            policy == null ||
            String.isBlank(policy.HEADER_BRANCH) ||
            policy.HEADER_BRANCH == 'null'
        ) {
            return '000';
        }
        return policy.HEADER_BRANCH.trim();
    }

    // EP key = NAKI__household__branch (3-part). Branch is part of the grain
    // so that two rows with the same policy number but different branches
    // (e.g. חובה 739 + מקיף 730) produce TWO separate Elementary_Policy__c
    // records instead of merging into one. householdId is kept (PFS-400): the
    // same policy number recurs across customers, so two households' identically
    // numbered policies must remain distinct EPs.
    private static String elementaryUniqueKey(
        ProdukziaWrapper.PolicyPayload policy,
        String householdId
    ) {
        return policy.MISPAR_POLISA_NAKI + '__' + householdId;
    }

    // Task 9 — Shirbit snapshot: a branch's total is the LATEST instance's
    // Premium_Delta__c (never summed across endorsements). Latest = max numeric
    // Tosefet_Version (a non-numeric version sorts as 0; tie -> last seen). Used
    // only for AGGREGATION_MODE='snapshot' branches in the premium recompute.
    private static Decimal latestDelta(List<Addition__c> rows) {
        Addition__c best;
        Decimal bestVer = null;
        for (Addition__c r : rows) {
            Decimal v;
            try {
                v = Decimal.valueOf(r.Tosefet_Version__c);
            } catch (Exception e) {
                v = 0;
            }
            if (bestVer == null || v >= bestVer) {
                bestVer = v;
                best = r;
            }
        }
        return (best != null &&
            best.Premium_Delta__c != null)
            ? best.Premium_Delta__c
            : 0;
    }

    /**
     * T10 holder — the row-coherent "current state" date trio plus the row's max
     * GIRSAT_TOSEFET version and max coverage-start used to pick the winning
     * (highest-tosefet) row. Kept as one object so the three dates always move
     * together (never per-field independent max).
     */
    private class CurrentDates {
        Integer version = 0;
        Date covStart;
        Date effective;
        Date expiration;
        Date insuranceEnd;
    }

    /**
     * T10 — flexible produkzia date parser. A LOCAL clone of
     * ElementaryPratBuilder.parseFlexibleDate (yyyy-MM-dd / yyyymmdd /
     * dd-MM-yyyy|dd/MM/yyyy). Duplicated rather than reused because EPB's helper
     * is private and that class is owned elsewhere; keep the two in sync.
     */
    private static Date parseElementaryDate(String input) {
        if (String.isBlank(input)) {
            return null;
        }
        input = input.trim();

        // 1. Native Salesforce format yyyy-MM-dd
        try {
            Date d = Date.valueOf(input);
            if (d.year() < 1900 || d.year() > 2100) {
                return null;
            }
            return d;
        } catch (Exception ex) {
            // ignore
        }

        // 2. yyyymmdd format
        if (Pattern.matches('^\\d{8}$', input)) {
            try {
                return Date.newInstance(
                    Integer.valueOf(input.substring(0, 4)),
                    Integer.valueOf(input.substring(4, 6)),
                    Integer.valueOf(input.substring(6, 8))
                );
            } catch (Exception ex) {
                // ignore
            }
        }

        // 3. dd/MM/yyyy or dd-MM-yyyy
        if (
            Pattern.matches(
                '^(0[1-9]|[12][0-9]|3[01])[/\\-](0[1-9]|1[0-2])[/\\-]\\d{4}$',
                input
            )
        ) {
            String[] parts = input.contains('/')
                ? input.split('/')
                : input.split('-');
            try {
                return Date.newInstance(
                    Integer.valueOf(parts[2]),
                    Integer.valueOf(parts[1]),
                    Integer.valueOf(parts[0])
                );
            } catch (Exception ex) {
                // ignore
            }
        }

        return null;
    }

    public class CustomException extends Exception {
    }

    private class PoliciesBatchProcessorException extends Exception {
    }
}