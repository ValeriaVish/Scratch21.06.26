public class MislakaBatchController implements Database.Batchable<SObject>, Database.Stateful {
    private String payloadId;
    private String loadId;
    private String productType;
    private Account carrier;
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
    MislakaBuilder builder = new MislakaBuilder();

    // PFS-400: cross-batch tally of cross-customer collisions and orphan
    // matches. Database.Stateful preserves these instance fields across
    // execute() calls so finish() can compute final Load_Status__c and
    // persist the full log to Event_File_Content__c.
    private Integer pfs400TotalRows = 0;
    private Integer pfs400SkippedRows = 0;
    private List<String> pfs400CollisionLog = new List<String>();

    public MislakaBatchController(
        String payloadId,
        String loadId,
        String productType,
        Account carrier
    ) {
        this.payloadId = payloadId;
        this.loadId = loadId;
        this.carrier = carrier;
        this.productType = productType;
    }

    // A "usable" external identifier is non-blank and not an all-zeros sentinel
    // ('0', '000', '000000000', ...). Mislaka/MoF files use both '' and
    // zero-strings to mean "no real id". Either value, bound into the bulk
    // `WHERE National_ID__c IN :ids OR Batch_External_ID__c IN :ids` lookups
    // below, degenerates to `IN ('')` / `IN ('000')` and matches every
    // blank/sentinel-id record (~the whole table on a large org), throwing
    // "Too many query rows: 50001" and rolling back the entire chunk.
    @TestVisible
    private static Boolean isUsableId(String value) {
        return String.isNotBlank(value) && value.replace('0', '').length() > 0;
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        List<Load_Identifier__c> loadIdentifiers = [
            SELECT
                Id,
                Name,
                File_Name__c,
                Load_Status__c,
                Potential__c,
                Insured_Person__c,
                Event_Type__c
            FROM Load_Identifier__c
            WHERE Id = :loadId
            LIMIT 1
        ];

        if (!loadIdentifiers.isEmpty()) {
            Load_Identifier__c loadIdentifier = loadIdentifiers[0];

            loadIdentifier.Load_Status__c = 'Processing';

            update loadIdentifier;
        }

        return Database.getQueryLocator(
            [
                SELECT
                    Id,
                    Payload_ID__c,
                    Policy_Json__c,
                    Load_Identifier__c,
                    Retry_Count__c,
                    Policy_Number__c,
                    Snapshot_Date__c,
                    Snapshot_Month__c,
                    Policy_Json_Overflow__c,
                    Is_Json_Split__c,
                    Life_Policy__c,
                    Source__c
                FROM Policy_Staging__c
                WHERE
                    Load_Identifier__c = :loadId
                    AND Status__c = 'Processing'
                    AND Payload_Id__c = :payloadId
            ]
        );
    }

    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        try {
            List<Load_Identifier__c> loadIdentifiers = [
                SELECT
                    Id,
                    Name,
                    File_Name__c,
                    Load_Status__c,
                    Potential__c,
                    Insured_Person__c,
                    Event_Type__c,
                    Selected_Owner__c,
                    Selected_Profit_Center__c,
                    Selected_Sell_Rep__c
                FROM Load_Identifier__c
                WHERE Id = :loadId
                LIMIT 1
            ];

            if (loadIdentifiers.isEmpty()) {
                pub.publishNotification(
                    'לא קיים במערכת לוג עם המזהה שהגיעה בבקשה: ' + loadId,
                    UserInfo.getUserId(),
                    null,
                    null
                );
                return;
            }

            Load_Identifier__c loadIdentifier = loadIdentifiers[0];

            // For 9100: Check if using existing Contact or Finance_Consult
            Boolean is9100WithContact = (loadIdentifier.Event_Type__c ==
            '9100' &&
            loadIdentifier.Insured_Person__c != null);
            Boolean is9100WithFinanceConsult = (loadIdentifier.Event_Type__c ==
            '9100' &&
            loadIdentifier.Potential__c != null);

            // Pre-fetch existing Contact for 9100 (query once, not in loop)
            Contact preExistingContact = null;
            if (is9100WithContact) {
                List<Contact> preContacts = [
                    SELECT
                        Id,
                        National_ID__c,
                        Batch_External_ID__c,
                        Household__c,
                        FirstName,
                        LastName
                    FROM Contact
                    WHERE Id = :loadIdentifier.Insured_Person__c
                    LIMIT 1
                ];
                if (!preContacts.isEmpty()) {
                    preExistingContact = preContacts[0];
                }
            }

            Set<String> accountIdNumbers = new Set<String>();
            Set<String> contactIdNumbers = new Set<String>();
            Set<String> insuredOnpoliciesIdNumbers = new Set<String>();
            Set<String> policyIdNumbers = new Set<String>();
            Set<String> agentIdNumbers = new Set<String>();
            Set<String> employersIdNumbers = new Set<String>();

            for (SObject s : scope) {
                Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
                String fullJson = stagingRecord.Policy_Json__c;

                if (
                    stagingRecord.Is_Json_Split__c &&
                    String.isNotBlank(stagingRecord.Policy_Json_Overflow__c)
                ) {
                    fullJson += stagingRecord.Policy_Json_Overflow__c;
                }

                MislakaWrapper.Policy policy = (MislakaWrapper.Policy) JSON.deserialize(
                    fullJson,
                    MislakaWrapper.Policy.class
                );

                if (
                    policy.YeshutLakoach != null &&
                    isUsableId(policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH)
                ) {
                    accountIdNumbers.add(
                        policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                    );
                    contactIdNumbers.add(
                        policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                    );
                }
                if (isUsableId(policy.MISPAR_POLISA_NAKI)) {
                    policyIdNumbers.add(policy.MISPAR_POLISA_NAKI);
                }

                if (isUsableId(policy.MPR_MEFITZ_BE_YATZRAN)) {
                    agentIdNumbers.add(policy.MPR_MEFITZ_BE_YATZRAN);
                }
                if (
                    policy.YeshutMaasik != null &&
                    !policy.YeshutMaasik.isEmpty()
                ) {
                    for (
                        MislakaWrapper.YeshutMaasik maasik : policy.YeshutMaasik
                    ) {
                        if (isUsableId(maasik.MISPAR_MEZAHE_MAASIK)) {
                            employersIdNumbers.add(maasik.MISPAR_MEZAHE_MAASIK);
                        }
                    }
                }
                if (policy.Kisuim != null && !policy.Kisuim.isEmpty()) {
                    for (MislakaWrapper.Kisui cover : policy.Kisuim) {
                        if (cover.Mutav != null && !cover.Mutav.isEmpty()) {
                            for (MislakaWrapper.Mutav mutav : cover.Mutav) {
                                if (isUsableId(mutav.MISPAR_ZIHUY_MUTAV)) {
                                    insuredOnpoliciesIdNumbers.add(
                                        mutav.MISPAR_ZIHUY_MUTAV
                                    );
                                }
                            }
                        }
                    }
                }
            }

            Map<String, Account> existingAccounts = new Map<String, Account>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Account
                    WHERE
                        National_ID__c IN :accountIdNumbers
                        OR Batch_External_ID__c IN :accountIdNumbers
                ]
            );

            Map<String, Account> accountsByExternalId = new Map<String, Account>();
            for (Account acc : existingAccounts.values()) {
                if (!String.isBlank(acc.National_ID__c)) {
                    accountsByExternalId.put(acc.National_ID__c, acc);
                }
                if (!String.isBlank(acc.Batch_External_ID__c)) {
                    accountsByExternalId.put(acc.Batch_External_ID__c, acc);
                }
            }

            Map<String, Contact> existingContacts = new Map<String, Contact>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Contact
                    WHERE
                        National_ID__c IN :contactIdNumbers
                        OR Batch_External_ID__c IN :contactIdNumbers
                ]
            );

            Map<String, Contact> contactsByExternalId = new Map<String, Contact>();
            for (Contact con : existingContacts.values()) {
                if (!String.isBlank(con.National_ID__c)) {
                    contactsByExternalId.put(con.National_ID__c, con);
                }
                if (!String.isBlank(con.Batch_External_ID__c)) {
                    contactsByExternalId.put(con.Batch_External_ID__c, con);
                }
            }

            Map<String, Contact> existingInsuredOnPolicies = new Map<String, Contact>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Contact
                    WHERE
                        National_ID__c IN :insuredOnpoliciesIdNumbers
                        OR Batch_External_ID__c IN :insuredOnpoliciesIdNumbers
                ]
            );

            Map<String, Agent_Number__c> existingAgents = new Map<String, Agent_Number__c>(
                [
                    SELECT
                        Id,
                        Agent_Number_in_the_Insure__c,
                        Contact_Person_Joint_Agent_Name__c,
                        Agent__c
                    FROM Agent_Number__c
                    WHERE
                        Agent_Number_in_the_Insure__c IN :agentIdNumbers
                        AND Insurance_Company__c = :carrier.Id
                ]
            );

            Map<String, Agent_Number__c> agentsByAgentNumber = new Map<String, Agent_Number__c>();

            for (Agent_Number__c agent : existingAgents.values()) {
                agentsByAgentNumber.put(
                    String.valueOf(agent.Agent_Number_in_the_Insure__c),
                    agent
                );
            }

            Map<String, Account> existingEmployers = new Map<String, Account>(
                [
                    SELECT Id, Batch_External_ID__c, National_ID__c
                    FROM Account
                    WHERE
                        National_ID__c IN :employersIdNumbers
                        OR Batch_External_ID__c IN :employersIdNumbers
                ]
            );

            Map<String, Account> employersByExternalId = new Map<String, Account>();
            for (Account employer : existingEmployers.values()) {
                if (!String.isBlank(employer.National_ID__c)) {
                    employersByExternalId.put(
                        employer.National_ID__c,
                        employer
                    );
                }
                if (!String.isBlank(employer.Batch_External_ID__c)) {
                    employersByExternalId.put(
                        employer.Batch_External_ID__c,
                        employer
                    );
                }
            }

            Map<String, Contact> insuredOnPoliciesByExternalId = new Map<String, Contact>();

            for (Contact con : existingInsuredOnPolicies.values()) {
                if (!String.isBlank(con.National_ID__c)) {
                    insuredOnPoliciesByExternalId.put(con.National_ID__c, con);
                }
                if (!String.isBlank(con.Batch_External_ID__c)) {
                    insuredOnPoliciesByExternalId.put(
                        con.Batch_External_ID__c,
                        con
                    );
                }
            }

            // PFS-400: SELECT owner Ids + National_IDs via relationship so the
            // per-row classifier (cross-customer collision / orphan / same
            // owner) can run without a second SOQL per match.
            Map<String, Life_Policy__c> existingPolicies = new Map<String, Life_Policy__c>(
                [
                    SELECT
                        Id,
                        Batch_External_ID__c,
                        Policy_Number__c,
                        Policy_Number_Normalized__c,
                        Insured_Person__c,
                        Insured_Person__r.National_ID__c,
                        Potential__c,
                        Potential__r.Insured_Person__r.National_ID__c
                    FROM Life_Policy__c
                    WHERE
                        Policy_Number_Normalized__c IN :policyIdNumbers
                        OR Batch_External_ID__c IN :policyIdNumbers
                        OR Policy_Number__c IN :policyIdNumbers
                ]
            );

            // One-to-many: a single policy number can resolve to multiple
            // existing Life records (legitimate same-number / different-owner
            // across customers, or pre-existing duplicates). The matcher below
            // iterates all candidates to find an owner-matching one before
            // deciding to INSERT a new record.
            Map<String, List<Life_Policy__c>> policiesByExternalId = new Map<String, List<Life_Policy__c>>();

            for (Life_Policy__c pol : existingPolicies.values()) {
                if (!String.isBlank(pol.Batch_External_ID__c)) {
                    if (
                        !policiesByExternalId.containsKey(
                            pol.Batch_External_ID__c
                        )
                    ) {
                        policiesByExternalId.put(
                            pol.Batch_External_ID__c,
                            new List<Life_Policy__c>()
                        );
                    }
                    policiesByExternalId.get(pol.Batch_External_ID__c)
                        .add(pol);
                }
                if (!String.isBlank(pol.Policy_Number_Normalized__c)) {
                    if (
                        !policiesByExternalId.containsKey(
                            pol.Policy_Number_Normalized__c
                        )
                    ) {
                        policiesByExternalId.put(
                            pol.Policy_Number_Normalized__c,
                            new List<Life_Policy__c>()
                        );
                    }
                    policiesByExternalId.get(pol.Policy_Number_Normalized__c)
                        .add(pol);
                }
                if (!String.isBlank(pol.Policy_Number__c)) {
                    if (
                        !policiesByExternalId.containsKey(pol.Policy_Number__c)
                    ) {
                        policiesByExternalId.put(
                            pol.Policy_Number__c,
                            new List<Life_Policy__c>()
                        );
                    }
                    policiesByExternalId.get(pol.Policy_Number__c).add(pol);
                }
            }

            List<SObject> chiledObjectToDelete = new List<SObject>();
            List<Account> accountsToInsert = new List<Account>();
            List<Account> employersToInsert = new List<Account>();
            List<Employer_to_Lead__c> employersToLeadInsert = new List<Employer_to_Lead__c>();
            List<Employer_to_Life_Policy__c> employersToLifePoliciesInsert = new List<Employer_to_Life_Policy__c>();
            List<Contact> contactsToInsert = new List<Contact>();
            List<Contact> contactsToUpdate = new List<Contact>();
            Map<Id, Account> contactToHouseholdMap = new Map<Id, Account>();
            List<Life_Policy__c> policiesToInsert = new List<Life_Policy__c>();
            List<Life_Policy__c> policiesToUpdate = new List<Life_Policy__c>();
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
            Set<Id> policiesToClean = new Set<Id>();

            // Per-policy carrier resolution: each policy carries CARRIER_VAT_ID
            // from the Mislaka file's per-product KOD-MEZAHE-YATZRAN element.
            // Look up the carrier Account directly by VAT — no default fallback.
            Set<String> knownVats = loadVatToNameMap().keySet();
            Map<String, Account> carriersByVat = new Map<String, Account>();
            if (!knownVats.isEmpty()) {
                for (Account a : [
                    SELECT Id, Name, Vat_Number__c
                    FROM Account
                    WHERE Vat_Number__c IN :knownVats
                ]) {
                    if (String.isNotBlank(a.Vat_Number__c)) {
                        carriersByVat.put(a.Vat_Number__c, a);
                    }
                }
            }

            for (SObject s : scope) {
                Policy_Staging__c stagingRecord = (Policy_Staging__c) s;
                try {
                    // PFS-400: track every row that enters processing.
                    pfs400TotalRows++;

                    String fullJson = stagingRecord.Policy_Json__c;
                    if (
                        stagingRecord.Is_Json_Split__c &&
                        String.isNotBlank(stagingRecord.Policy_Json_Overflow__c)
                    ) {
                        fullJson += stagingRecord.Policy_Json_Overflow__c;
                    }

                    MislakaWrapper.Policy policy = (MislakaWrapper.Policy) JSON.deserialize(
                        fullJson,
                        MislakaWrapper.Policy.class
                    );

                    this.carrier = resolveCarrierByVat(
                        policy.CARRIER_VAT_ID,
                        carriersByVat
                    );

                    Id policyRecordTypeId = MislakaWrapper.getProductRecordTypeId(
                        (!String.isBlank(policy.productType))
                            ? policy.productType
                            : productType
                    );

                    Account acc = null;
                    Contact insured = null;

                    // 9100 with Contact: use existing Contact and its Household
                    // Use Contact's National_ID__c or Batch_External_ID__c, NOT JSON data
                    if (is9100WithContact && preExistingContact != null) {
                        insured = preExistingContact;
                        // Key from Contact, not JSON
                        String contactKey = String.isNotBlank(
                                preExistingContact.National_ID__c
                            )
                            ? preExistingContact.National_ID__c
                            : preExistingContact.Batch_External_ID__c;

                        if (preExistingContact.Household__c != null) {
                            acc = new Account(
                                Id = preExistingContact.Household__c
                            );
                        } else {
                            // Contact has no Household - create from Contact data
                            acc = String.isNotBlank(contactKey)
                                ? accountsByExternalId.get(contactKey)
                                : null;
                            if (acc == null) {
                                acc = builder.createAccountFromContact(
                                    preExistingContact
                                );
                                if (acc != null) {
                                    accountsToInsert.add(acc);
                                    if (String.isNotBlank(contactKey)) {
                                        accountsByExternalId.put(
                                            contactKey,
                                            acc
                                        );
                                    }
                                    // Track Contact to update with new Household
                                    contactToHouseholdMap.put(
                                        preExistingContact.Id,
                                        acc
                                    );
                                }
                            } else {
                                // Account already exists in map, link Contact to it
                                contactToHouseholdMap.put(
                                    preExistingContact.Id,
                                    acc
                                );
                            }
                        }
                    }
                    // 9100 with Finance_Consult: no Contact, no Household needed
                    else if (is9100WithFinanceConsult) {
                        // insured = null, acc = null - policy uses Potential__c
                    }
                    // 2100 or other: original logic - create from JSON
                    else {
                        String accKey = policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH;
                        acc = accountsByExternalId.get(accKey);
                        if (acc == null) {
                            acc = builder.createAccount(policy.YeshutLakoach);
                            if (acc != null) {
                                accountsToInsert.add(acc);
                                if (!String.isBlank(accKey)) {
                                    accountsByExternalId.put(accKey, acc);
                                }
                            }
                        }

                        if (acc == null) {
                            // No Account could be built/found for this row's
                            // customer. Mark the staging row Failed so ops can
                            // see it instead of silently leaving it in
                            // Processing forever.
                            String entry =
                                'Policy ' +
                                policy.MISPAR_POLISA_NAKI +
                                ': could not resolve/create Account for customer ' +
                                accKey +
                                ' → row skipped, no Life_Policy created or updated';
                            pfs400CollisionLog.add(entry);
                            pfs400SkippedRows++;
                            stagingRecord.Status__c = 'Failed';
                            stagingRecord.Error_Message__c = trim255(entry);
                            stagingRecord.Retry_Count__c = (stagingRecord.Retry_Count__c ==
                                null
                                ? 1
                                : stagingRecord.Retry_Count__c + 1);
                            stagingRecordsToUpdate.add(stagingRecord);
                            continue;
                        }

                        insured = contactsByExternalId.get(accKey);
                        if (insured == null) {
                            insured = builder.createContact(
                                policy.YeshutLakoach,
                                acc
                            );
                            if (insured != null) {
                                contactsToInsert.add(insured);
                                if (!String.isBlank(accKey)) {
                                    contactsByExternalId.put(accKey, insured);
                                }
                            }
                        }

                        if (insured == null) {
                            String entry =
                                'Policy ' +
                                policy.MISPAR_POLISA_NAKI +
                                ': could not resolve/create Contact for customer ' +
                                accKey +
                                ' → row skipped, no Life_Policy created or updated';
                            pfs400CollisionLog.add(entry);
                            pfs400SkippedRows++;
                            stagingRecord.Status__c = 'Failed';
                            stagingRecord.Error_Message__c = trim255(entry);
                            stagingRecord.Retry_Count__c = (stagingRecord.Retry_Count__c ==
                                null
                                ? 1
                                : stagingRecord.Retry_Count__c + 1);
                            stagingRecordsToUpdate.add(stagingRecord);
                            continue;
                        }
                    }

                    String policyKey = policy.MISPAR_POLISA_NAKI;
                    List<Life_Policy__c> candidatePolicies = policiesByExternalId.containsKey(
                            policyKey
                        )
                        ? policiesByExternalId.get(policyKey)
                        : new List<Life_Policy__c>();

                    // Rule: UPDATE only when policy number AND owner match an
                    // existing record. Any other case (different owner, orphan,
                    // or missing IDs) → INSERT a new policy. Iterate ALL
                    // candidates sharing the policy number to avoid losing the
                    // owner-matching one to a map collision; only fall through
                    // to INSERT when none of the candidates match the inbound
                    // owner.
                    Life_Policy__c lifePolicy = null;
                    String inboundNationalIdForLog = null;
                    if (!candidatePolicies.isEmpty()) {
                        String inboundNationalId = (policy.YeshutLakoach ==
                            null)
                            ? null
                            : policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH;
                        inboundNationalIdForLog = inboundNationalId;

                        for (Life_Policy__c candidate : candidatePolicies) {
                            Boolean isSameOwner;
                            if (is9100WithContact) {
                                // Path 3: pre-existing Contact known by Id.
                                isSameOwner = (preExistingContact != null &&
                                candidate.Insured_Person__c ==
                                preExistingContact.Id);
                            } else if (is9100WithFinanceConsult) {
                                // Path 4: pre-existing Finance_Consult known by Id.
                                isSameOwner = (loadIdentifier.Potential__c !=
                                null &&
                                candidate.Potential__c ==
                                loadIdentifier.Potential__c);
                            } else {
                                // Path 5 / 2100: Contact may be brand-new in
                                // this batch, so compare via National_ID.
                                String existingOwnerNationalId = candidate.Insured_Person__r
                                    ?.National_ID__c ??
                                    candidate.Potential__r
                                        ?.Insured_Person__r
                                        ?.National_ID__c;
                                isSameOwner = (String.isNotBlank(
                                    inboundNationalId
                                ) &&
                                String.isNotBlank(existingOwnerNationalId) &&
                                existingOwnerNationalId == inboundNationalId);
                            }

                            if (isSameOwner) {
                                lifePolicy = candidate;
                                break;
                            }
                        }

                        if (lifePolicy == null) {
                            // No owner-matching candidate among the N
                            // existing records — INSERT a new one.
                            pfs400CollisionLog.add(
                                'Policy ' +
                                    policyKey +
                                    ': ' +
                                    candidatePolicies.size() +
                                    ' existing record(s), none matched inbound owner (NationalId=' +
                                    inboundNationalIdForLog +
                                    ') → INSERTING new'
                            );
                        }
                    }

                    if (lifePolicy == null) {
                        lifePolicy = builder.createPolicy(
                            policy,
                            acc,
                            insured,
                            null,
                            carrier,
                            policyRecordTypeId,
                            agentsByAgentNumber,
                            loadIdentifier,
                            stagingRecord.Source__c
                        );
                        if (lifePolicy != null) {
                            policiesToInsert.add(lifePolicy);
                            if (!String.isBlank(policyKey)) {
                                if (
                                    !policiesByExternalId.containsKey(
                                        policyKey
                                    )
                                ) {
                                    policiesByExternalId.put(
                                        policyKey,
                                        new List<Life_Policy__c>()
                                    );
                                }
                                policiesByExternalId.get(policyKey)
                                    .add(lifePolicy);
                            }
                        } else {
                            // Builder refused to construct the Life_Policy.
                            // Surface this — otherwise the staging row would
                            // stay in Processing with no record created.
                            String entry =
                                'Policy ' +
                                policyKey +
                                ': builder.createPolicy returned null on INSERT path → no Life_Policy created';
                            pfs400CollisionLog.add(entry);
                            pfs400SkippedRows++;
                            stagingRecord.Status__c = 'Failed';
                            stagingRecord.Error_Message__c = trim255(entry);
                            stagingRecord.Retry_Count__c = (stagingRecord.Retry_Count__c ==
                                null
                                ? 1
                                : stagingRecord.Retry_Count__c + 1);
                            stagingRecordsToUpdate.add(stagingRecord);
                            continue;
                        }
                    } else {
                        lifePolicy = builder.createPolicy(
                            policy,
                            acc,
                            insured,
                            lifePolicy,
                            carrier,
                            policyRecordTypeId,
                            agentsByAgentNumber,
                            loadIdentifier,
                            stagingRecord.Source__c
                        );
                        if (lifePolicy != null) {
                            policiesToUpdate.add(lifePolicy);
                            // The candidate is already in the list under
                            // policyKey — no need to re-put. Updates mutate
                            // the same reference.
                        }
                        if (lifePolicy.Id != null) {
                            policiesToClean.add(lifePolicy.Id);
                        }
                    }
                    if (
                        policy.YeshutMaasik != null &&
                        !policy.YeshutMaasik.isEmpty()
                    ) {
                        for (
                            MislakaWrapper.YeshutMaasik maasik : policy.YeshutMaasik
                        ) {
                            Account employer = (employersByExternalId.get(
                                    maasik.MISPAR_MEZAHE_MAASIK
                                ) != null)
                                ? employersByExternalId.get(
                                      maasik.MISPAR_MEZAHE_MAASIK
                                  )
                                : accountsByExternalId.get(
                                      maasik.MISPAR_MEZAHE_MAASIK
                                  );
                            List<SObject> employerList = new List<SObject>();
                            if (employer == null) {
                                if (
                                    accountIdNumbers.contains(
                                        maasik.MISPAR_MEZAHE_MAASIK
                                    )
                                ) {
                                    employerList = builder.handleEmployer(
                                        maasik,
                                        insured,
                                        lifePolicy,
                                        loadIdentifier,
                                        acc
                                    );
                                } else {
                                    employerList = builder.handleEmployer(
                                        maasik,
                                        insured,
                                        lifePolicy,
                                        loadIdentifier,
                                        null
                                    );
                                }
                            } else {
                                employerList = builder.handleEmployer(
                                    maasik,
                                    insured,
                                    lifePolicy,
                                    loadIdentifier,
                                    employer
                                );
                            }
                            for (SObject employerObject : employerList) {
                                if (employerObject instanceof Account) {
                                    employer = (Account) employerObject;
                                    if (employer != null) {
                                        employersToInsert.add(employer);
                                        if (
                                            !String.isBlank(
                                                employer.National_ID__c
                                            )
                                        ) {
                                            employersByExternalId.put(
                                                employer.National_ID__c,
                                                employer
                                            );
                                            accountsByExternalId.put(
                                                employer.National_ID__c,
                                                employer
                                            );
                                        }
                                    }
                                } else if (
                                    employerObject instanceof Employer_to_Lead__c
                                ) {
                                    Employer_to_Lead__c employerToLead = (Employer_to_Lead__c) employerObject;
                                    if (
                                        employerToLead != null &&
                                        employerToLead.Lead__c != null
                                    )
                                        employersToLeadInsert.add(
                                            employerToLead
                                        );
                                } else if (
                                    employerObject instanceof Employer_to_Life_Policy__c
                                ) {
                                    Employer_to_Life_Policy__c employerToPolicy = (Employer_to_Life_Policy__c) employerObject;
                                    if (
                                        employerToPolicy != null &&
                                        employerToPolicy.Life_Policy__c != null
                                    )
                                        employersToLifePoliciesInsert.add(
                                            employerToPolicy
                                        );
                                }
                            }
                        }
                    }

                    if (policy.Tsua != null) {
                        Yield__c yield = builder.createYield(
                            policy.Tsua,
                            lifePolicy,
                            acc,
                            insured,
                            carrier,
                            loadIdentifier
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
                            ProFin__Power_of_Attorney_Details__c powerOfAttorneyDetailsRecord = builder.createPowerOfAttorneyDetails(
                                pm,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Loan__c loan = builder.createLoan(
                                l,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Claim__c claim = builder.createClaim(
                                c,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Balance_Detail__c balancePerut = builder.createBalanceDetails(
                                perut,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Collection__c collection = builder.createCollection(
                                gvia,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Employment_Detail__c employmentDetailRecord = builder.createEmploymentDetail(
                                employmentDetail,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Retirement_Balance__c retirementBalance = builder.createRetirementBalance(
                                yitra,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
                            );
                            if (retirementBalance != null) {
                                RetirementBalanceToInsert.add(
                                    retirementBalance
                                );
                                if (
                                    yitra.kupa != null && !yitra.kupa.isEmpty()
                                ) {
                                    for (MislakaWrapper.Kupa k : yitra.kupa) {
                                        Kupa__c kupa = builder.createKupa(
                                            k,
                                            lifePolicy,
                                            acc,
                                            insured,
                                            carrier,
                                            loadIdentifier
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
                            Deposit__c deposit = builder.createDeposit(
                                hafrasha,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Investment_Route__c investment = builder.createInvestment(
                                maslul,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Last_Deposit_Details__c lastDeposit = builder.createLastDepositDetails(
                                lastHafkada,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                                        Details_of_Last_Deposit__c detailsLastDeposit = builder.createDetailsLastDeposit(
                                            detailsOfLastDeposit,
                                            lifePolicy,
                                            acc,
                                            insured,
                                            carrier,
                                            loadIdentifier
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
                            Deposit_Details_from_Start_of_Year__c startYearDepositRecord = builder.createStartYearDeposite(
                                startYearDeposit,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Annual_Deposits__c annualyDepositRecord = builder.createAnnualDeposit(
                                annualyDeposit,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Withdrawal_Transfer__c meshicaNiudRecord = builder.createWithdrawlTransfer(
                                meshicaNiud,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Arrears__c chovPigurRecord = builder.createArrears(
                                chovPigur,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Reported_Month_Actual_Expenses__c hotzaBafoalRecord = builder.createReportActualExpense(
                                hotzaBafoal,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Balance_Details_for_End_of_Previous_Year__c perutLesofShanaRecord = builder.createPerutLesofShana(
                                perutLesofShana,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Balance__c balance = builder.createBalance(
                                yitra,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Management_Fee__c managment = builder.createManagment(
                                mv,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Period_Balance_Details__c periodBalanceRecord = builder.createPeriodBalance(
                                periodBalance,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Liquidity_and_Benefit__c liquidityBenfitRecord = builder.createliquidityBenfit(
                                liquidityBenfit,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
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
                            Other_Balances__c otherBalanceRecord = builder.createOtherBalance(
                                otherBalance,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier
                            );
                            if (otherBalanceRecord != null) {
                                otherBalancesToInsert.add(otherBalanceRecord);
                            }
                        }
                    }

                    if (policy.Kisuim != null && !policy.Kisuim.isEmpty()) {
                        for (MislakaWrapper.Kisui c : policy.Kisuim) {
                            Policy_Coverage__c cover = builder.createCover(
                                c,
                                lifePolicy,
                                acc,
                                insured,
                                carrier,
                                loadIdentifier,
                                stagingRecord.Source__c
                            );
                            if (cover != null) {
                                coversToInsert.add(cover);
                            }
                            if (c.Mutav != null && !c.Mutav.isEmpty()) {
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
                                            contactIdNumbers.contains(
                                                mutav.MISPAR_ZIHUY_MUTAV
                                            )
                                        ) {
                                            insuredList = builder.handleInsuredPersonOnPolicy(
                                                mutav,
                                                lifePolicy,
                                                acc,
                                                insured,
                                                loadIdentifier
                                            );
                                        } else {
                                            insuredList = builder.handleInsuredPersonOnPolicy(
                                                mutav,
                                                lifePolicy,
                                                acc,
                                                null,
                                                loadIdentifier
                                            );
                                        }
                                    } else {
                                        insuredList = builder.handleInsuredPersonOnPolicy(
                                            mutav,
                                            lifePolicy,
                                            acc,
                                            contactInsuredOnPolicy,
                                            loadIdentifier
                                        );
                                    }
                                    for (SObject insuredObject : insuredList) {
                                        if (insuredObject instanceof Contact) {
                                            Contact insuredOnPolicyContact = (Contact) insuredObject;
                                            if (
                                                insuredOnPolicyContact != null
                                            ) {
                                                contactsToInsert.add(
                                                    insuredOnPolicyContact
                                                );
                                                String natId = insuredOnPolicyContact.National_ID__c;
                                                if (!String.isBlank(natId)) {
                                                    contactsByExternalId.put(
                                                        natId,
                                                        insuredOnPolicyContact
                                                    );
                                                    insuredOnPoliciesByExternalId.put(
                                                        natId,
                                                        insuredOnPolicyContact
                                                    );
                                                }
                                            }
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

                    Input_From_External_System__c input = builder.createInput(
                        loadId,
                        lifePolicy,
                        acc,
                        insured,
                        carrier,
                        loadIdentifier
                    );
                    if (input != null) {
                        inputsToInsert.add(input);
                    }

                    if (
                        lifePolicy != null && String.isNotBlank(lifePolicy.Id)
                    ) {
                        stagingRecord.Life_Policy__c = lifePolicy.Id;
                    } else if (lifePolicy != null) {
                        stagingRecord.Life_Policy__r = new Life_Policy__c(
                            Batch_External_ID__c = lifePolicy.Batch_External_ID__c
                        );
                    }
                    stagingRecordsToUpdate.add(stagingRecord);
                } catch (Exception ex) {
                    stagingRecord.Status__c = 'Failed';
                    stagingRecord.Error_Message__c = trim255(ex.getMessage());
                    stagingRecord.Retry_Count__c = (stagingRecord.Retry_Count__c ==
                        null
                        ? 1
                        : stagingRecord.Retry_Count__c + 1);
                    stagingRecordsToUpdate.add(stagingRecord);
                } finally {
                    this.carrier = null;
                }
            }

            if (!policiesToClean.isEmpty()) {
                chiledObjectToDelete.addAll(
                    builder.deleteRelatedPolicyChildren(policiesToClean)
                );
            }

            if (!accountsToInsert.isEmpty()) {
                handleUpsertAccounts(accountsToInsert, 'Accounts');
            }

            if (!contactsToInsert.isEmpty()) {
                handleInsert(contactsToInsert, 'Contacts');
            }

            // Update Contacts with new Household after Accounts are upserted
            if (!contactToHouseholdMap.isEmpty()) {
                for (Id contactId : contactToHouseholdMap.keySet()) {
                    Account household = contactToHouseholdMap.get(contactId);
                    if (household != null && household.Id != null) {
                        Contact conToUpdate = new Contact(
                            Id = contactId,
                            Household__c = household.Id
                        );
                        contactsToUpdate.add(conToUpdate);
                    }
                }
                if (!contactsToUpdate.isEmpty()) {
                    handleUpdate(contactsToUpdate, 'Contacts (Household link)');
                }
            }

            if (!employersToInsert.isEmpty()) {
                handleUpsertAccounts(employersToInsert, 'Employers');
            }

            if (!policiesToInsert.isEmpty()) {
                handleInsert(policiesToInsert, 'Life Policies');
            }

            if (!policiesToUpdate.isEmpty()) {
                handleUpdate(policiesToUpdate, 'Life Policies');
            }

            if (!chiledObjectToDelete.isEmpty()) {
                handleDelete(chiledObjectToDelete);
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
        } catch (Exception e) {
            System.Debug(e);
            pub.publishNotification(
                'שגיאה בקליטת מסלקה: ' + trim255(e.getMessage()),
                UserInfo.getUserId(),
                null,
                null
            );
        }
    }

    public void finish(Database.BatchableContext bc) {
        try {
            List<Load_Identifier__c> loadIdentifiers = [
                SELECT
                    Id,
                    Name,
                    File_Name__c,
                    Load_Status__c,
                    Event_File_Content__c
                FROM Load_Identifier__c
                WHERE Id = :loadId
                LIMIT 1
            ];

            List<Policy_Staging__c> staging = [
                SELECT Id, Status__c, Payload_ID__c, Load_Identifier__c
                FROM Policy_Staging__c
                WHERE
                    Load_Identifier__c = :loadId
                    AND Status__c = 'Processing'
                    AND Payload_Id__c = :payloadId
            ];

            if (!staging.isEmpty()) {
                for (Policy_Staging__c stagRecord : staging) {
                    stagRecord.Status__c = 'Complete';
                }
                Database.update(staging, false);
            }

            if (!loadIdentifiers.isEmpty()) {
                Load_Identifier__c loadIdentifier = loadIdentifiers[0];

                // PFS-400: pick Load_Status__c based on the cross-batch tally.
                // - 0 skips → Completed (current behavior)
                // - any skips → Completed with errors
                // Aligns with PoliciesBatchProcessor (Produkzia): the batch is
                // treated as finished regardless of per-row failures. Ops drill
                // into per-row Error_Message__c + Event_File_Content__c.
                if (pfs400SkippedRows == 0 || pfs400TotalRows == 0) {
                    loadIdentifier.Load_Status__c = 'Completed';
                } else {
                    loadIdentifier.Load_Status__c = 'Completed with errors';
                }

                // PFS-400: persist the structured collision log so ops can
                // triage from the Load_Identifier__c record itself.
                if (!pfs400CollisionLog.isEmpty()) {
                    String header =
                        '=== PFS-400 Collision Log ===\nBatch: ' +
                        loadIdentifier.Id +
                        ' | Total rows: ' +
                        pfs400TotalRows +
                        ' | Skipped: ' +
                        pfs400SkippedRows +
                        '\n\n';
                    String body = String.join(pfs400CollisionLog, '\n');
                    String prev = loadIdentifier.Event_File_Content__c;
                    loadIdentifier.Event_File_Content__c =
                        (prev == null ? '' : prev + '\n\n') +
                        header +
                        body;
                }

                update loadIdentifier;
                Integer num = 0;
                if (!staging.isEmpty()) {
                    num = staging.Size();
                }
                pub.publishNotification(
                    'אצווה מבקשת מסלקה נטענה בהצלחה ' +
                        loadIdentifier.Name +
                        ' - מספר פוליסות: ' +
                        num,
                    loadIdentifier.Id,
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
            System.Debug('Error Finish: ' + e);
        }
    }

    @TestVisible
    private static Map<String, String> loadVatToNameMap() {
        try {
            StaticResource sr = [
                SELECT Body
                FROM StaticResource
                WHERE Name = 'Mislaka_Plan_Carrier_Map'
                LIMIT 1
            ];
            Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(
                sr.Body.toString()
            );
            Map<String, Object> rawMap = (Map<String, Object>) parsed.get('vatToName');
            if (rawMap == null) {
                return new Map<String, String>();
            }
            Map<String, String> result = new Map<String, String>();
            for (String key : rawMap.keySet()) {
                result.put(key, String.valueOf(rawMap.get(key)));
            }
            return result;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.WARN,
                'Mislaka_Plan_Carrier_Map not loaded: ' + e.getMessage()
            );
            return new Map<String, String>();
        }
    }

    @TestVisible
    private static Account resolveCarrierByVat(
        String carrierVatId,
        Map<String, Account> carriersByVat
    ) {
        if (String.isBlank(carrierVatId) || carriersByVat.isEmpty()) {
            return null;
        }
        return carriersByVat.get(carrierVatId);
    }

    private void handleInsert(List<SObject> records, String recordType) {
        if (records.isEmpty()) {
            return;
        }
        List<SObject> toInsert = new List<SObject>();
        Set<SObject> uniqueRecordsSet = new Set<SObject>();

        for (SObject s : records) {
            if (s.Id != null) {
                continue;
            }
            uniqueRecordsSet.add(s);
        }

        toInsert.addAll(uniqueRecordsSet);

        if (!toInsert.isEmpty()) {
            Database.SaveResult[] results = Database.insert(toInsert, false);
            processErrors(results, toInsert, recordType, 'Insert');
        }
    }

    private void handleUpsertAccounts(
        List<Account> records,
        String recordType
    ) {
        if (records.isEmpty()) {
            return;
        }
        List<Account> toUpsert = new List<Account>();
        Set<String> seenExternalIds = new Set<String>();

        for (Account acc : records) {
            if (acc.Id != null) {
                continue;
            }
            String extId = acc.Batch_External_ID__c;
            if (String.isNotBlank(extId) && !seenExternalIds.contains(extId)) {
                seenExternalIds.add(extId);
                toUpsert.add(acc);
            }
        }

        if (!toUpsert.isEmpty()) {
            Database.UpsertResult[] results = Database.upsert(
                toUpsert,
                Account.Batch_External_ID__c,
                false
            );
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) {
                    for (Database.Error err : results[i].getErrors()) {
                        System.debug(
                            'Upsert Error [' +
                                recordType +
                                ']: ' +
                                err.getMessage()
                        );
                    }
                }
            }
        }
    }

    private void handleDelete(List<SObject> records) {
        if (records.isEmpty()) {
            return;
        }

        Map<String, Map<Id, SObject>> groupedByTypeAndId = new Map<String, Map<Id, SObject>>();

        for (SObject sobj : records) {
            if (sobj.Id == null) {
                continue;
            }
            String typeName = String.valueOf(sobj.getSObjectType());
            if (!groupedByTypeAndId.containsKey(typeName)) {
                groupedByTypeAndId.put(typeName, new Map<Id, SObject>());
            }

            groupedByTypeAndId.get(typeName).put(sobj.Id, sobj);
        }

        for (String typeName : groupedByTypeAndId.keySet()) {
            List<SObject> uniqueRecordsOfType = new List<SObject>(
                groupedByTypeAndId.get(typeName).values()
            );
            if (!uniqueRecordsOfType.isEmpty()) {
                Database.DeleteResult[] results = Database.delete(
                    uniqueRecordsOfType,
                    false
                );
                processErrorsDelete(
                    results,
                    uniqueRecordsOfType,
                    typeName,
                    'Delete'
                );
            }
        }
    }

    private void handleUpdate(List<SObject> records, String recordType) {
        if (records.isEmpty()) {
            return;
        }
        Map<String, Map<Id, SObject>> groupedByTypeAndId = new Map<String, Map<Id, SObject>>();

        for (SObject sobj : records) {
            if (sobj.Id == null) {
                continue;
            }

            String typeName = String.valueOf(sobj.getSObjectType());
            if (!groupedByTypeAndId.containsKey(typeName)) {
                groupedByTypeAndId.put(typeName, new Map<Id, SObject>());
            }

            groupedByTypeAndId.get(typeName).put(sobj.Id, sobj);
        }

        for (String typeName : groupedByTypeAndId.keySet()) {
            List<SObject> uniqueRecordsOfType = new List<SObject>(
                groupedByTypeAndId.get(typeName).values()
            );

            if (!uniqueRecordsOfType.isEmpty()) {
                Database.SaveResult[] results = Database.update(
                    uniqueRecordsOfType,
                    false
                );
                processErrors(results, uniqueRecordsOfType, typeName, 'Update');
            }
        }
    }

    private void processErrors(
        Database.SaveResult[] results,
        List<SObject> records,
        String recordType,
        String operation
    ) {
        List<SObject> failedRecords = new List<SObject>();
        List<Input_From_External_System__c> failedInputs = new List<SObject>();
        Id inputRecordTypeId = Schema.SObjectType.Input_From_External_System__c
            .getRecordTypeInfosByDeveloperName()
            .get('Mislaka')
            .getRecordTypeId();

        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                failedRecords.add(records[i]);
                for (Database.Error err : results[i].getErrors()) {
                    Input_From_External_System__c input = new Input_From_External_System__c();
                    input.Load_Identifier_Lookup__c = loadId;
                    input.Failed__c = true;
                    input.RecordTypeId = inputRecordTypeId;
                    input.Error__c =
                        'recordType: ' +
                        recordType +
                        '\noperation: ' +
                        operation +
                        '\nerror: ' +
                        trim255(err.getMessage());
                    failedInputs.add(input);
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

    private void processErrorsDelete(
        Database.DeleteResult[] results,
        List<SObject> records,
        String recordType,
        String operation
    ) {
        List<SObject> failedRecords = new List<SObject>();
        List<Input_From_External_System__c> failedInputs = new List<SObject>();
        Set<System.StatusCode> ignoreStatusCodes = new Set<System.StatusCode>{
            StatusCode.ENTITY_IS_DELETED
        };
        Id inputRecordTypeId = Schema.SObjectType.Input_From_External_System__c
            .getRecordTypeInfosByDeveloperName()
            .get('Mislaka')
            .getRecordTypeId();

        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                Boolean allErrorsIgnoredForRow = true;
                for (Database.Error err : results[i].getErrors()) {
                    if (ignoreStatusCodes.contains(err.getStatusCode())) {
                        System.debug(
                            'Ignoring ENTITY_IS_DELETED for ' +
                                recordType +
                                ' Id=' +
                                records[i].Id
                        );
                        continue;
                    }
                    allErrorsIgnoredForRow = false;
                    failedRecords.add(records[i]);
                    Input_From_External_System__c input = new Input_From_External_System__c();
                    input.Load_Identifier_Lookup__c = loadId;
                    input.Failed__c = true;
                    input.RecordTypeId = inputRecordTypeId;
                    input.Error__c =
                        'recordType: ' +
                        recordType +
                        '\noperation: ' +
                        operation +
                        '\nerror: ' +
                        trim255(err.getMessage());
                    failedInputs.add(input);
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

    public class CustomException extends Exception {
    }
}