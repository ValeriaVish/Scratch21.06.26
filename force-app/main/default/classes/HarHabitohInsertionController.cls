public class HarHabitohInsertionController implements Queueable, Database.AllowsCallouts {
    public String recordId;
    public ProFin__Load_Identifier__c loadIdentifier;
    public List<HarHabituchWrapper.PolicyPayload> policies;
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

    public HarHabitohInsertionController(
        ProFin__Load_Identifier__c loadIdentifier,
        String recordId,
        List<HarHabituchWrapper.PolicyPayload> policies
    ) {
        this.recordId = recordId;
        this.loadIdentifier = loadIdentifier;
        this.policies = policies;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    public void execute(QueueableContext context) {
        try {
            List<Contact> contacts = [
                SELECT Id, Name
                FROM Contact
                WHERE Id = :recordId
            ];

            List<Finance_Consult__c> finances = [
                SELECT Id, Name
                FROM Finance_Consult__c
                WHERE Id = :recordId
            ];

            Integer total = (policies == null) ? 0 : policies.size();

            if (!contacts.isEmpty()) {
                Contact contact = contacts[0];
                Integer issueCount = handleContact(
                    contact,
                    loadIdentifier,
                    policies
                );
                loadIdentifier.Load_Status__c = computeLoadStatus(
                    issueCount,
                    total
                );
                update loadIdentifier;

                pub.publishNotification(
                    'מידע מהר הביטוח נכנס עבור ' + contact.Name,
                    loadIdentifier.Id,
                    null,
                    null
                );
            }

            if (!finances.isEmpty()) {
                Finance_Consult__c finance = finances[0];
                Integer issueCount = handleFinance(
                    finance,
                    loadIdentifier,
                    policies
                );
                loadIdentifier.Load_Status__c = computeLoadStatus(
                    issueCount,
                    total
                );
                update loadIdentifier;
                pub.publishNotification(
                    'מידע מהר הביטוח נכנס עבור ' + finance.Name,
                    loadIdentifier.Id,
                    null,
                    null
                );
            }
        } catch (Exception e) {
            // PFS-398: mark load as Failed and persist exception details so the
            // load record itself reflects the failure (instead of staying at
            // 'Waiting For Data'). Use a nested try/catch so a failure here
            // never swallows the original notification.
            try {
                if (loadIdentifier != null) {
                    loadIdentifier.Load_Status__c = 'Failed';
                    String prev = loadIdentifier.Event_File_Content__c;
                    loadIdentifier.Event_File_Content__c =
                        (prev == null ? '' : prev + '\n\n') +
                        '=== Uncaught exception ===\n' +
                        e.getMessage();
                    update loadIdentifier;
                }
            } catch (Exception ignored) {
            }
            pub.publishNotification(
                'שגיאה בטעינת נתונים מהר הביטוח - ' + e.getMessage(),
                recordId,
                null,
                null
            );
        }
    }

    /**
     * Maps the total per-row issue count (cross-customer collisions +
     * unresolved-carrier rows) and the inbound payload size to a Load_Status__c
     * picklist value.
     * - 0 issues → Completed
     * - any issues (1 row up to 100%) → Completed with errors
     * - uncaught exceptions are handled by the outer catch → Failed
     *
     * Aligns with PoliciesBatchProcessor (Produkzia): the load is treated as
     * "finished" regardless of per-row failures. Ops drill into
     * Event_File_Content__c for per-issue detail.
     */
    private static String computeLoadStatus(Integer issueCount, Integer total) {
        if (total == null || total == 0) {
            return 'Completed';
        }
        if (issueCount == null || issueCount == 0) {
            return 'Completed';
        }
        return 'Completed with errors';
    }

    /**
     * Appends a structured collision log to the load record's
     * Event_File_Content__c LongTextArea so ops can triage skipped rows
     * directly from the Load_Identifier__c record (PFS-400).
     */
    private static void appendCollisionLog(
        Load_Identifier__c log,
        List<String> entries,
        Integer total,
        Integer skipCount
    ) {
        if (entries == null || entries.isEmpty()) {
            return;
        }
        String header =
            '=== PFS-400 Collision Log ===\nBatch: ' +
            log.Id +
            ' | Total rows: ' +
            total +
            ' | Skipped: ' +
            skipCount +
            '\n\n';
        String body = String.join(entries, '\n');
        String prev = log.Event_File_Content__c;
        log.Event_File_Content__c =
            (prev == null ? '' : prev + '\n\n') +
            header +
            body;
    }

    /**
     * Appends a carrier-lookup-miss log section to Event_File_Content__c.
     * Same pattern as appendCollisionLog — rows are still inserted but with
     * a null carrier, so ops can see which COMPANY strings failed to resolve
     * against the Insurance_Companies Account list and either:
     *  - add an alias / fix the Account name, or
     *  - escalate normalization in ProdukziaWrapper.getCarrierId.
     */
    private static void appendCarrierMissLog(
        Load_Identifier__c log,
        List<String> entries,
        Integer total,
        Integer missCount
    ) {
        if (entries == null || entries.isEmpty()) {
            return;
        }
        String header =
            '=== Carrier Lookup Miss Log ===\nBatch: ' +
            log.Id +
            ' | Total rows: ' +
            total +
            ' | Unresolved carrier: ' +
            missCount +
            '\n\n';
        String body = String.join(entries, '\n');
        String prev = log.Event_File_Content__c;
        log.Event_File_Content__c =
            (prev == null ? '' : prev + '\n\n') +
            header +
            body;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    private Integer handleContact(
        Contact contact,
        Load_Identifier__c log,
        List<HarHabituchWrapper.PolicyPayload> policies
    ) {
        Set<String> lifePolicyNumbers = new Set<String>();
        Map<String, Life_Policy__c> lifePoliciesByExternalId = new Map<String, Life_Policy__c>();
        List<Life_Policy__c> lifePoliciesForCover = new List<Life_Policy__c>();
        Map<String, List<HarHabituchWrapper.Covers>> lifeCoversByPolicyId = new Map<String, List<HarHabituchWrapper.Covers>>();

        Set<String> elementaryPolicyNumbers = new Set<String>();
        Map<String, Elementary_Policy__c> elementarypoliciesByExternalId = new Map<String, Elementary_Policy__c>();
        List<Elementary_Policy__c> elementaryPoliciesForCover = new List<Elementary_Policy__c>();
        Map<String, List<HarHabituchWrapper.Covers>> elementaryCoversByPolicyId = new Map<String, List<HarHabituchWrapper.Covers>>();

        List<Policy_Coverage__c> coversToInsert = new List<Policy_Coverage__c>();
        List<Input_From_External_System__c> inputList = new List<Input_From_External_System__c>();
        // PFS-400: per-row collision tracking
        List<String> collisionLog = new List<String>();
        Integer skipCount = 0;
        // Carrier-lookup miss tracking — rows are still inserted but their
        // Carrier__c stays null. Surfaced via appendCarrierMissLog and folded
        // into the overall issue count for computeLoadStatus.
        List<String> carrierMissLog = new List<String>();
        Integer carrierMissCount = 0;
        Id inputRecordTypeId = SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Har_Habituch')
            .getRecordTypeId();

        for (HarHabituchWrapper.PolicyPayload policy : policies) {
            if (policy.TAG == 'ELEMENTARY') {
                elementaryPolicyNumbers.add(policy.POLICY_NUMBER);
            } else {
                lifePolicyNumbers.add(policy.POLICY_NUMBER);
            }
        }

        Map<String, Life_Policy__c> existingLifePolicies = new Map<String, Life_Policy__c>(
            [
                SELECT
                    Id,
                    Policy_Number__c,
                    Policy_Number_Normalized__c,
                    Potential__c,
                    Insured_Person__c,
                    Carrier__c,
                    Data_Validity_Date__c
                FROM Life_Policy__c
                WHERE Policy_Number__c IN :lifePolicyNumbers
            ]
        );

        Map<String, Elementary_Policy__c> existingElementaryPolicies = new Map<String, Elementary_Policy__c>(
            [
                SELECT
                    Id,
                    Policy_Number__c,
                    Lead__c,
                    Insured_Person__c,
                    Insurance_Company__c,
                    Effective_Date__c
                FROM Elementary_Policy__c
                WHERE Policy_Number__c IN :elementaryPolicyNumbers
            ]
        );

        for (Life_Policy__c pol : existingLifePolicies.values()) {
            lifePoliciesByExternalId.put(pol.Policy_Number__c, pol);
        }

        for (Elementary_Policy__c pol : existingElementaryPolicies.values()) {
            elementarypoliciesByExternalId.put(pol.Policy_Number__c, pol);
        }

        for (HarHabituchWrapper.PolicyPayload policy : policies) {
            Account carrier = ProdukziaWrapper.getCarrierId(policy.COMPANY);
            Life_Policy__c existLifePolicy = lifePoliciesByExternalId.get(
                policy.POLICY_NUMBER
            );
            Elementary_Policy__c existElementaryPolicy = elementarypoliciesByExternalId.get(
                policy.POLICY_NUMBER
            );

            // PFS-400: classify existing record by owner before update path.
            // Same owner → continue to UPDATE. Different owner → SKIP + log.
            // Orphan (no owner) → null out, fall through to INSERT new + log.
            if (policy.TAG == 'ELEMENTARY') {
                if (existElementaryPolicy != null) {
                    Boolean isOrphan = (existElementaryPolicy.Insured_Person__c ==
                    null &&
                    existElementaryPolicy.Lead__c == null);
                    Boolean isSameOwner = (existElementaryPolicy.Insured_Person__c ==
                    contact.Id);
                    if (!isSameOwner) {
                        if (isOrphan) {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': orphan Elementary record (' +
                                    existElementaryPolicy.Id +
                                    ') → INSERTED new'
                            );
                            existElementaryPolicy = null;
                        } else {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': cross-customer collision on Elementary (existing record=' +
                                    existElementaryPolicy.Id +
                                    ', Insured_Person=' +
                                    existElementaryPolicy.Insured_Person__c +
                                    ', Lead=' +
                                    existElementaryPolicy.Lead__c +
                                    ') → SKIPPED'
                            );
                            skipCount++;
                            continue;
                        }
                    }
                }
            } else {
                if (existLifePolicy != null) {
                    Boolean isOrphan = (existLifePolicy.Insured_Person__c ==
                    null &&
                    existLifePolicy.Potential__c == null);
                    Boolean isSameOwner = (existLifePolicy.Insured_Person__c ==
                    contact.Id);
                    if (!isSameOwner) {
                        if (isOrphan) {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': orphan Life record (' +
                                    existLifePolicy.Id +
                                    ') → INSERTED new'
                            );
                            existLifePolicy = null;
                        } else {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': cross-customer collision on Life (existing record=' +
                                    existLifePolicy.Id +
                                    ', Insured_Person=' +
                                    existLifePolicy.Insured_Person__c +
                                    ', Potential=' +
                                    existLifePolicy.Potential__c +
                                    ') → SKIPPED'
                            );
                            skipCount++;
                            continue;
                        }
                    }
                }
            }

            // Row will be inserted from this point. Log carrier-lookup miss
            // only now so PFS-400 SKIPPED rows aren't counted twice and the
            // log message doesn't lie about an insert that never happened.
            if (carrier == null && String.isNotBlank(policy.COMPANY)) {
                carrierMissLog.add(
                    'Policy ' +
                        policy.POLICY_NUMBER +
                        ': carrier lookup failed for COMPANY=\'' +
                        policy.COMPANY +
                        '\' → INSERTED with null Carrier__c'
                );
                carrierMissCount++;
            }

            Input_From_External_System__c input = new Input_From_External_System__c();
            input.Insured_Person__c = contact.Id;
            input.RecordTypeId = inputRecordTypeId;

            if (log.Id != null) {
                input.Load_Identifier_Lookup__c = log.Id;
            }

            if (policy.POLICY_NUMBER != null) {
                input.Policy_Number__c = policy.POLICY_NUMBER;
            }

            if (carrier != null) {
                input.Carrier__c = carrier.Id;
            }

            if (policy.TAG == 'ELEMENTARY') {
                Elementary_Policy__c elementaryPolicy = handleElementary(
                    policy,
                    existElementaryPolicy,
                    true,
                    contact.Id,
                    carrier
                );
                if (elementaryPolicy.Id == null) {
                    continue;
                }
                elementaryCoversByPolicyId.put(
                    elementaryPolicy.Id,
                    policy.Covers
                );
                elementaryPoliciesForCover.add(elementaryPolicy);
                input.Elementary_Policy__c = elementaryPolicy.Id;
                inputList.add(input);
            } else {
                Life_Policy__c lifePolicy = handleLife(
                    policy,
                    existLifePolicy,
                    true,
                    contact.Id,
                    carrier
                );
                if (lifePolicy.Id == null) {
                    continue;
                }
                lifeCoversByPolicyId.put(lifePolicy.Id, policy.Covers);
                lifePoliciesForCover.add(lifePolicy);
                input.Life_Policy__c = lifePolicy.Id;
                inputList.add(input);
            }
        }

        for (Life_Policy__c lPolicy : lifePoliciesForCover) {
            List<HarHabituchWrapper.Covers> covers = lifeCoversByPolicyId.get(
                lPolicy.Id
            );
            if (covers.isEmpty()) {
                continue;
            }
            List<Policy_Coverage__c> coversRecords = handleCovers(
                contact.Id,
                lPolicy.Id,
                lPolicy.Carrier__c,
                covers,
                true,
                true
            );
            if (coversRecords != null && !coversRecords.isEmpty()) {
                coversToInsert.addAll(coversRecords);
            }
        }

        for (Elementary_Policy__c ePolicy : elementaryPoliciesForCover) {
            List<HarHabituchWrapper.Covers> covers = elementaryCoversByPolicyId.get(
                ePolicy.Id
            );
            if (covers.isEmpty()) {
                continue;
            }
            List<Policy_Coverage__c> coversRecords = handleCovers(
                contact.Id,
                ePolicy.Id,
                ePolicy.Insurance_Company__c,
                covers,
                true,
                false
            );
            if (coversRecords != null && !coversRecords.isEmpty()) {
                coversToInsert.addAll(coversRecords);
            }
        }

        if (!coversToInsert.isEmpty()) {
            DataBase.insert(coversToInsert, false);
        }

        DataBase.insert(inputList, false);

        // PFS-400: persist collision log so the load record reflects what was skipped.
        appendCollisionLog(log, collisionLog, policies.size(), skipCount);
        appendCarrierMissLog(
            log,
            carrierMissLog,
            policies.size(),
            carrierMissCount
        );
        return skipCount + carrierMissCount;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    private Integer handleFinance(
        Finance_Consult__c finance,
        Load_Identifier__c log,
        List<HarHabituchWrapper.PolicyPayload> policies
    ) {
        Set<String> lifePolicyNumbers = new Set<String>();
        Map<String, Life_Policy__c> lifePoliciesByExternalId = new Map<String, Life_Policy__c>();
        List<Life_Policy__c> lifePoliciesForCover = new List<Life_Policy__c>();
        Map<String, List<HarHabituchWrapper.Covers>> lifeCoversByPolicyId = new Map<String, List<HarHabituchWrapper.Covers>>();

        Set<String> elementaryPolicyNumbers = new Set<String>();
        Map<String, Elementary_Policy__c> elementarypoliciesByExternalId = new Map<String, Elementary_Policy__c>();
        List<Elementary_Policy__c> elementaryPoliciesForCover = new List<Elementary_Policy__c>();
        Map<String, List<HarHabituchWrapper.Covers>> elementaryCoversByPolicyId = new Map<String, List<HarHabituchWrapper.Covers>>();

        List<Policy_Coverage__c> coversToInsert = new List<Policy_Coverage__c>();
        List<Input_From_External_System__c> inputList = new List<Input_From_External_System__c>();
        // PFS-400: per-row collision tracking
        List<String> collisionLog = new List<String>();
        Integer skipCount = 0;
        // Carrier-lookup miss tracking — rows are still inserted but their
        // Carrier__c stays null. Surfaced via appendCarrierMissLog and folded
        // into the overall issue count for computeLoadStatus.
        List<String> carrierMissLog = new List<String>();
        Integer carrierMissCount = 0;
        Id inputRecordTypeId = SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Har_Habituch')
            .getRecordTypeId();

        for (HarHabituchWrapper.PolicyPayload policy : policies) {
            if (policy.TAG == 'ELEMENTARY') {
                elementaryPolicyNumbers.add(policy.POLICY_NUMBER);
            } else {
                lifePolicyNumbers.add(policy.POLICY_NUMBER);
            }
        }

        Map<String, Life_Policy__c> existingLifePolicies = new Map<String, Life_Policy__c>(
            [
                SELECT
                    Id,
                    Policy_Number__c,
                    Policy_Number_Normalized__c,
                    Potential__c,
                    Insured_Person__c,
                    Carrier__c,
                    Data_Validity_Date__c
                FROM Life_Policy__c
                WHERE Policy_Number__c IN :lifePolicyNumbers
            ]
        );

        Map<String, Elementary_Policy__c> existingElementaryPolicies = new Map<String, Elementary_Policy__c>(
            [
                SELECT
                    Id,
                    Policy_Number__c,
                    Lead__c,
                    Insured_Person__c,
                    Insurance_Company__c,
                    Effective_Date__c
                FROM Elementary_Policy__c
                WHERE Policy_Number__c IN :elementaryPolicyNumbers
            ]
        );

        for (Life_Policy__c pol : existingLifePolicies.values()) {
            lifePoliciesByExternalId.put(pol.Policy_Number__c, pol);
        }

        for (Elementary_Policy__c pol : existingElementaryPolicies.values()) {
            elementarypoliciesByExternalId.put(pol.Policy_Number__c, pol);
        }

        for (HarHabituchWrapper.PolicyPayload policy : policies) {
            Account carrier = ProdukziaWrapper.getCarrierId(policy.COMPANY);
            Life_Policy__c existLifePolicy = lifePoliciesByExternalId.get(
                policy.POLICY_NUMBER
            );
            Elementary_Policy__c existElementaryPolicy = elementarypoliciesByExternalId.get(
                policy.POLICY_NUMBER
            );

            // PFS-400: classify existing record by owner before update path.
            // For Finance flow, the owner field is Potential__c on Life and
            // Lead__c on Elementary.
            if (policy.TAG == 'ELEMENTARY') {
                if (existElementaryPolicy != null) {
                    Boolean isOrphan = (existElementaryPolicy.Insured_Person__c ==
                    null &&
                    existElementaryPolicy.Lead__c == null);
                    Boolean isSameOwner = (existElementaryPolicy.Lead__c ==
                    finance.Id);
                    if (!isSameOwner) {
                        if (isOrphan) {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': orphan Elementary record (' +
                                    existElementaryPolicy.Id +
                                    ') → INSERTED new'
                            );
                            existElementaryPolicy = null;
                        } else {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': cross-customer collision on Elementary (existing record=' +
                                    existElementaryPolicy.Id +
                                    ', Insured_Person=' +
                                    existElementaryPolicy.Insured_Person__c +
                                    ', Lead=' +
                                    existElementaryPolicy.Lead__c +
                                    ') → SKIPPED'
                            );
                            skipCount++;
                            continue;
                        }
                    }
                }
            } else {
                if (existLifePolicy != null) {
                    Boolean isOrphan = (existLifePolicy.Insured_Person__c ==
                    null &&
                    existLifePolicy.Potential__c == null);
                    Boolean isSameOwner = (existLifePolicy.Potential__c ==
                    finance.Id);
                    if (!isSameOwner) {
                        if (isOrphan) {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': orphan Life record (' +
                                    existLifePolicy.Id +
                                    ') → INSERTED new'
                            );
                            existLifePolicy = null;
                        } else {
                            collisionLog.add(
                                'Policy ' +
                                    policy.POLICY_NUMBER +
                                    ': cross-customer collision on Life (existing record=' +
                                    existLifePolicy.Id +
                                    ', Insured_Person=' +
                                    existLifePolicy.Insured_Person__c +
                                    ', Potential=' +
                                    existLifePolicy.Potential__c +
                                    ') → SKIPPED'
                            );
                            skipCount++;
                            continue;
                        }
                    }
                }
            }

            // Row will be inserted from this point. Log carrier-lookup miss
            // only now so PFS-400 SKIPPED rows aren't counted twice and the
            // log message doesn't lie about an insert that never happened.
            if (carrier == null && String.isNotBlank(policy.COMPANY)) {
                carrierMissLog.add(
                    'Policy ' +
                        policy.POLICY_NUMBER +
                        ': carrier lookup failed for COMPANY=\'' +
                        policy.COMPANY +
                        '\' → INSERTED with null Carrier__c'
                );
                carrierMissCount++;
            }

            Input_From_External_System__c input = new Input_From_External_System__c();
            input.Potential__c = finance.Id;
            input.RecordTypeId = inputRecordTypeId;

            if (log.Id != null) {
                input.Load_Identifier_Lookup__c = log.Id;
            }

            if (policy.POLICY_NUMBER != null) {
                input.Policy_Number__c = policy.POLICY_NUMBER;
            }

            if (carrier != null) {
                input.Carrier__c = carrier.Id;
            }

            if (policy.TAG == 'ELEMENTARY') {
                Elementary_Policy__c elementaryPolicy = handleElementary(
                    policy,
                    existElementaryPolicy,
                    false,
                    finance.Id,
                    carrier
                );
                if (elementaryPolicy.Id == null) {
                    continue;
                }
                elementaryCoversByPolicyId.put(
                    elementaryPolicy.Id,
                    policy.Covers
                );
                elementaryPoliciesForCover.add(elementaryPolicy);
                input.Elementary_Policy__c = elementaryPolicy.Id;
                inputList.add(input);
            } else {
                Life_Policy__c lifePolicy = handleLife(
                    policy,
                    existLifePolicy,
                    false,
                    finance.Id,
                    carrier
                );
                if (lifePolicy.Id == null) {
                    continue;
                }
                lifeCoversByPolicyId.put(lifePolicy.Id, policy.Covers);
                lifePoliciesForCover.add(lifePolicy);
                input.Life_Policy__c = lifePolicy.Id;
                inputList.add(input);
            }
        }

        for (Life_Policy__c lPolicy : lifePoliciesForCover) {
            List<HarHabituchWrapper.Covers> covers = lifeCoversByPolicyId.get(
                lPolicy.Id
            );
            if (covers.isEmpty()) {
                continue;
            }
            List<Policy_Coverage__c> coversRecords = handleCovers(
                finance.Id,
                lPolicy.Id,
                lPolicy.Carrier__c,
                covers,
                false,
                true
            );
            if (coversRecords != null && !coversRecords.isEmpty()) {
                coversToInsert.addAll(coversRecords);
            }
        }

        for (Elementary_Policy__c ePolicy : elementaryPoliciesForCover) {
            List<HarHabituchWrapper.Covers> covers = elementaryCoversByPolicyId.get(
                ePolicy.Id
            );
            if (covers.isEmpty()) {
                continue;
            }
            List<Policy_Coverage__c> coversRecords = handleCovers(
                finance.Id,
                ePolicy.Id,
                ePolicy.Insurance_Company__c,
                covers,
                false,
                false
            );
            if (coversRecords != null && !coversRecords.isEmpty()) {
                coversToInsert.addAll(coversRecords);
            }
        }

        if (!coversToInsert.isEmpty()) {
            DataBase.insert(coversToInsert, false);
        }

        DataBase.insert(inputList, false);

        // PFS-400: persist collision log so the load record reflects what was skipped.
        appendCollisionLog(log, collisionLog, policies.size(), skipCount);
        appendCarrierMissLog(
            log,
            carrierMissLog,
            policies.size(),
            carrierMissCount
        );
        return skipCount + carrierMissCount;
    }

    private Life_Policy__c handleLife(
        HarHabituchWrapper.PolicyPayload policy,
        Life_Policy__c existPolicy,
        Boolean isContact,
        String recordId,
        Account carrier
    ) {
        Life_Policy__c lifePolicy;
        Id policyRecordTypeId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
            policy.covers,
            false
        );

        if (existPolicy != null) {
            lifePolicy = existPolicy;

            lifePolicy.Data_Validity_Date__c = Date.today();

            if (String.isNotBlank(policy.POLICY_NUMBER)) {
                lifePolicy.Policy_Number__c = policy.POLICY_NUMBER;
            }

            if (String.isNotBlank(policy.MAIN_BRANCH)) {
                lifePolicy.Main_Branch__c = policy.MAIN_BRANCH;
            }

            if (String.isNotBlank(policy.ACTIVE)) {
                lifePolicy.Policy_Status__c = policy.ACTIVE;
            }

            if (isContact) {
                if (lifePolicy.Insured_Person__c == null) {
                    lifePolicy.Insured_Person__c = recordId;
                }
            } else {
                if (lifePolicy.Potential__c == null) {
                    lifePolicy.Potential__c = recordId;
                }
            }
            if (carrier != null) {
                lifePolicy.Carrier__c = carrier.Id;
            }
            handleDelete(lifePolicy.Id, true);
            update lifePolicy;
            return lifePolicy;
        }

        lifePolicy = new Life_Policy__c();
        lifePolicy.Data_Validity_Date__c = Date.today();

        if (
            policy.PRODUCT_TYPE != null &&
            policy.MAIN_BRANCH != null &&
            policy.POLICY_NUMBER != null
        ) {
            String name =
                policy.PRODUCT_TYPE +
                '-' +
                policy.MAIN_BRANCH +
                '-' +
                policy.POLICY_NUMBER;
            if (name.length() <= 80) {
                lifePolicy.Name = name;
            }
        }

        if (String.isNotBlank(policy.POLICY_NUMBER)) {
            lifePolicy.Policy_Number__c = policy.POLICY_NUMBER;
        }

        if (String.isNotBlank(policy.MAIN_BRANCH)) {
            lifePolicy.Main_Branch__c = policy.MAIN_BRANCH;
        }

        if (String.isNotBlank(policy.ACTIVE)) {
            lifePolicy.Policy_Status__c = policy.ACTIVE;
        }

        if (isContact) {
            lifePolicy.Insured_Person__c = recordId;
        } else {
            lifePolicy.Potential__c = recordId;
        }

        if (carrier != null) {
            lifePolicy.Carrier__c = carrier.Id;
        }

        if (policyRecordTypeId != null) {
            lifePolicy.RecordTypeId = policyRecordTypeId;
        }
        lifePolicy.Source__c = 'Har Habitoh';

        insert lifePolicy;
        return lifePolicy;
    }

    private Elementary_Policy__c handleElementary(
        HarHabituchWrapper.PolicyPayload policy,
        Elementary_Policy__c existPolicy,
        Boolean isContact,
        String recordId,
        Account carrier
    ) {
        Elementary_Policy__c elementaryPolicy;
        Id policyRecordTypeId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
            policy.covers,
            true
        );

        if (existPolicy != null) {
            elementaryPolicy = existPolicy;
            elementaryPolicy.Effective_Date__c = Date.today();

            if (String.isNotBlank(policy.POLICY_NUMBER)) {
                elementaryPolicy.Policy_Number__c = policy.POLICY_NUMBER;
            }

            if (String.isNotBlank(policy.MAIN_BRANCH)) {
                elementaryPolicy.Main_Branch__c = policy.MAIN_BRANCH;
            }

            if (String.isNotBlank(policy.ACTIVE)) {
                elementaryPolicy.Status__c = policy.ACTIVE;
            }

            if (isContact) {
                if (elementaryPolicy.Insured_Person__c == null) {
                    elementaryPolicy.Insured_Person__c = recordId;
                }
            } else {
                if (elementaryPolicy.Lead__c == null) {
                    elementaryPolicy.Lead__c = recordId;
                }
            }

            if (carrier != null) {
                elementaryPolicy.Insurance_Company__c = carrier.Id;
            }
            handleDelete(elementaryPolicy.Id, false);
            update elementaryPolicy;
            return elementaryPolicy;
        }

        elementaryPolicy = new Elementary_Policy__c();
        elementaryPolicy.Effective_Date__c = Date.today();

        if (
            policy.PRODUCT_TYPE != null &&
            policy.MAIN_BRANCH != null &&
            policy.POLICY_NUMBER != null
        ) {
            String name =
                policy.PRODUCT_TYPE +
                '-' +
                policy.MAIN_BRANCH +
                '-' +
                policy.POLICY_NUMBER;
            if (name.length() <= 80) {
                elementaryPolicy.Name = name;
            }
        }

        if (String.isNotBlank(policy.POLICY_NUMBER)) {
            elementaryPolicy.Policy_Number__c = policy.POLICY_NUMBER;
        }

        if (String.isNotBlank(policy.MAIN_BRANCH)) {
            elementaryPolicy.Main_Branch__c = policy.MAIN_BRANCH;
        }

        if (String.isNotBlank(policy.ACTIVE)) {
            elementaryPolicy.Status__c = policy.ACTIVE;
        }

        if (isContact) {
            elementaryPolicy.Insured_Person__c = recordId;
        } else {
            elementaryPolicy.Lead__c = recordId;
        }

        if (carrier != null) {
            elementaryPolicy.Insurance_Company__c = carrier.Id;
        }

        if (policyRecordTypeId != null) {
            elementaryPolicy.RecordTypeId = policyRecordTypeId;
        }
        elementaryPolicy.Policy_Source__c = 'Har Habitoh';

        insert elementaryPolicy;
        return elementaryPolicy;
    }

    private List<Policy_Coverage__c> handleCovers(
        String recordId,
        String policyId,
        String carrierId,
        List<HarHabituchWrapper.Covers> covers,
        Boolean isContact,
        Boolean isLife
    ) {
        List<Policy_Coverage__c> coversRecords = new List<Policy_Coverage__c>();
        Decimal sumPremium = 0;
        Date firstStartDate;
        Date firstEndDate;

        for (HarHabituchWrapper.Covers cover : covers) {
            Policy_Coverage__c coverRecord = new Policy_Coverage__c();
            Date startDate = parseHarHabituchDate(cover.START_DATE);
            Date endDate = parseHarHabituchDate(cover.END_DATE);

            if (startDate != null) {
                coverRecord.Insurance_Start_Date__c = startDate;
                if (firstStartDate == null) {
                    firstStartDate = startDate;
                }
            }
            if (endDate != null) {
                coverRecord.Insurance_End_Date__c = endDate;
                if (firstEndDate == null) {
                    firstEndDate = endDate;
                }
            }

            if (!String.isEmpty(carrierId)) {
                coverRecord.Carrier__c = carrierId;
            }
            coverRecord.Source__c = 'Har Habituh';

            if (cover.SECONDARY_BRANCH != null) {
                coverRecord.Name = cover.SECONDARY_BRANCH;
            }

            if (String.isNotBlank(cover.PREMIUME_AMOUNT_IN_NIS)) {
                coverRecord.Actual_Insurance_Payment_Cur__c = Decimal.valueOf(
                    cover.PREMIUME_AMOUNT_IN_NIS
                );
                sumPremium += Decimal.valueOf(cover.PREMIUME_AMOUNT_IN_NIS);
            }

            if (String.isNotBlank(cover.PLAN_CLASTIFIED)) {
                coverRecord.Individual_group_coverage__c = cover.PLAN_CLASTIFIED;
            }

            if (isContact) {
                coverRecord.Contact__c = recordId;
            } else {
                coverRecord.Potential__c = recordId;
            }

            if (isLife) {
                coverRecord.Life_Policy__c = policyId;
            } else {
                coverRecord.Elementary_Policy__c = policyId;
            }

            coversRecords.add(coverRecord);
        }
        if (sumPremium > 0) {
            if (isLife) {
                List<Life_Policy__c> currentLifePolicies = [
                    SELECT Id, Policy_Number__c, Premium__c
                    FROM Life_Policy__c
                    WHERE Id = :policyId
                ];
                if (!currentLifePolicies.isEmpty()) {
                    Life_Policy__c currentLifePolicy = currentLifePolicies[0];
                    currentLifePolicy.Premium__c = sumPremium;
                    currentLifePolicy.Insurance_Start_Date__c = firstStartDate;
                    currentLifePolicy.End_Date_Of_The_Insurance_Period__c = firstEndDate;
                    update currentLifePolicy;
                }
            } else {
                List<Elementary_Policy__c> currentElementaryPolicies = [
                    SELECT Id, Policy_Number__c
                    FROM Elementary_Policy__c
                    WHERE Id = :policyId
                ];
                if (!currentElementaryPolicies.isEmpty()) {
                    Elementary_Policy__c currentElementaryPolicy = currentElementaryPolicies[0];
                    currentElementaryPolicy.Premium_Amount__c = sumPremium;
                    currentElementaryPolicy.Insurance_Start_Date__c = firstStartDate;
                    currentElementaryPolicy.Insurance_End_Date__c = firstEndDate;
                    update currentElementaryPolicy;
                }
            }
        }
        return coversRecords;
    }

    private Date parseHarHabituchDate(String raw) {
        if (String.isBlank(raw)) {
            return null;
        }

        raw = raw.trim();

        // Ignore non-date values
        if (raw == 'לכל החיים' || raw == 'מתחדש') {
            return null;
        }

        // Handle dd/MM/yyyy (e.g. 01/01/2025)
        if (raw.contains('/')) {
            List<String> parts = raw.split('/');
            if (parts.size() == 3) {
                Integer day = Integer.valueOf(parts[0]);
                Integer month = Integer.valueOf(parts[1]);
                Integer year = Integer.valueOf(parts[2]);
                return Date.newInstance(year, month, day);
            }
        }

        // Fallback – if the string is in yyyy-MM-dd format
        try {
            return Date.valueOf(raw);
        } catch (Exception e) {
            // Not a valid Date format – treat as no date
            return null;
        }
    }

    private void handleDelete(String PolicyId, Boolean isLife) {
        List<SObject> toDelete = new List<SObject>();
        if (isLife) {
            toDelete.addAll(
                [
                    SELECT Id
                    FROM Policy_Coverage__c
                    WHERE Life_Policy__c = :PolicyId
                ]
            );
        } else {
            toDelete.addAll(
                [
                    SELECT Id
                    FROM Policy_Coverage__c
                    WHERE Elementary_Policy__c = :PolicyId
                ]
            );
        }
        if (!toDelete.isEmpty()) {
            Database.Delete(toDelete, false);
        }
    }
}