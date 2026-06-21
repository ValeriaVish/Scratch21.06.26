public class ElementaryPratBuilder {
    public Elementary_Policy__c createPolicy(
        ProdukziaWrapper.PolicyPayload payloadObj,
        Account account,
        Contact contact,
        Elementary_Policy__c existPolicy,
        Account carrier,
        Map<String, Agent_Number__c> agentsByAgentNumber,
        String ownerId,
        String profitCenterId,
        String sellRepId
    ) {
        String agentNumber;

        // Determine Record Type from RECORD_TYPE field (mapped in JSON by Python parser)
        String recordTypeName = 'Policy';
        if (String.isNotBlank(payloadObj.RECORD_TYPE)) {
            recordTypeName = getRecordTypeDevName(payloadObj.RECORD_TYPE);
        } else if (String.isNotBlank(payloadObj.HEADER_BRANCH)) {
            // Fallback: compute from HEADER_BRANCH if RECORD_TYPE not provided
            recordTypeName = getRecordTypeName(payloadObj.HEADER_BRANCH);
        }

        Schema.RecordTypeInfo rtInfo = Schema.SObjectType.Elementary_Policy__c.getRecordTypeInfosByDeveloperName()
            .get(recordTypeName);
        if (rtInfo == null) {
            rtInfo = Schema.SObjectType.Elementary_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Policy');
        }
        Id policyRecordTypeId = (rtInfo != null)
            ? rtInfo.getRecordTypeId()
            : null;

        Elementary_Policy__c policy = (existPolicy != null)
            ? existPolicy
            : new Elementary_Policy__c();

        if (ownerId != null) {
            policy.OwnerId = ownerId;
        }

        if (profitCenterId != null) {
            policy.Profit_Center__c = profitCenterId;
        }

        if (sellRepId != null) {
            policy.Sell_Rep__c = sellRepId;
        }

        try {
            agentNumber = String.valueOf(
                Decimal.valueOf(payloadObj.MPR_MEFITZ_BE_YATZRAN)
            );
        } catch (Exception e) {
            System.debug(
                'Skipping invalid decimal: ' + payloadObj.MPR_MEFITZ_BE_YATZRAN
            );
        }

        Agent_Number__c agentNumberRecord;
        if (agentsByAgentNumber != null) {
            agentNumberRecord = agentsByAgentNumber.get(agentNumber);
        }

        policy.Policy_Source__c = 'Insurance Company';

        if (agentNumberRecord != null) {
            policy.Agent__c = agentNumberRecord.Contact_Person_Joint_Agent_Name__c;
            // Sell_Rep__c is optional. The SOQL that loads existPolicy /
            // agentNumberRecord doesn't always include the field — reading
            // a non-queried field throws SObjectException and would abort
            // the policy build for what is just a missing optional value.
            // getPopulatedFieldsAsMap() lets un-queried Sell_Rep__c /
            // Agent__c degrade silently to null.
            Map<String, Object> populatedPolicyFields = policy.getPopulatedFieldsAsMap();
            Boolean sellRepEmpty =
                !populatedPolicyFields.containsKey('Sell_Rep__c') ||
                populatedPolicyFields.get('Sell_Rep__c') == null;
            if (sellRepEmpty) {
                Map<String, Object> populated = agentNumberRecord.getPopulatedFieldsAsMap();
                if (populated.containsKey('Agent__c')) {
                    policy.Sell_Rep__c = (Id) populated.get('Agent__c');
                }
            }
            policy.Agent_Number__c = agentNumberRecord.Id;
        }

        if (carrier != null) {
            policy.Insurance_Company__c = carrier.Id;
        }

        if (policyRecordTypeId != null) {
            policy.RecordTypeId = policyRecordTypeId;
        }

        // Link Account (Household)
        if (String.isNotBlank(account.Id)) {
            if (policy.Household__c == null) {
                policy.Household__c = account.Id;
            }
        } else if (String.isNotBlank(account.Batch_External_ID__c)) {
            if (policy.Household__c == null) {
                policy.Household__r = new Account(
                    Batch_External_ID__c = account.Batch_External_ID__c
                );
            }
        }

        // Link Contact (Insured Person)
        if (String.isNotBlank(contact.Id)) {
            if (policy.Insured_Person__c == null) {
                policy.Insured_Person__c = contact.Id;
            }
        } else if (String.isNotBlank(contact.Batch_External_ID__c)) {
            if (policy.Insured_Person__c == null) {
                policy.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (payloadObj.MISPAR_POLISA_O_HESHBON != null) {
            policy.Policy_Number__c = payloadObj.MISPAR_POLISA_O_HESHBON;
        }

        if (payloadObj.MISPAR_POLISA_NAKI != null) {
            policy.Unique_Policy_Number__c = payloadObj.MISPAR_POLISA_NAKI;
        }

        // Convert payloadObj to a Map<String, Object>
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(payloadObj)
        );

        // Build name from branch name or plan code
        String policyName = '';
        if (
            payloadMap.containsKey('ANAF_BITUACH_NAME') &&
            payloadMap.get('ANAF_BITUACH_NAME') != null
        ) {
            policyName = String.valueOf(payloadMap.get('ANAF_BITUACH_NAME'));
        }
        if (String.isBlank(policyName) || policyName == '0') {
            policyName = (payloadObj.SHEM_TOCHNIT != null &&
                payloadObj.SHEM_TOCHNIT != '0')
                ? payloadObj.SHEM_TOCHNIT
                : '';
        }
        policy.Name = (String.isNotBlank(policyName))
            ? policyName
            : 'Elementary Policy';

        // Map SUG_POLISA values to picklist values
        if (
            payloadMap.containsKey('SUG_POLISA') &&
            payloadMap.get('SUG_POLISA') != null
        ) {
            String sugPolisa = String.valueOf(payloadMap.get('SUG_POLISA'));
            if (sugPolisa == '1') {
                policy.Policy_Type__c = 'New';
            } else if (sugPolisa == '2') {
                policy.Policy_Type__c = 'Renewal';
            }
        }

        // Mapping string fields
        Map<String, String> stringFields = new Map<String, String>{
            'MISPAR_RECHEV' => 'Car_Number__c',
            'SHNAT_YITZUR_RECHEV' => 'Vehicle_Production_Year__c',
            'DEGEM_RECHEV' => 'Vehicle_Manufacturer__c',
            'ANAF_BITUACH' => 'Main_Branch__c',
            'ANAF_MISHI' => 'Secondary_Branch__c',
            'MISPAR_SHLADA' => 'Policy_Number_External__c',
            'GIRSAT_TOSEFET' => 'Tosefet__c'
        };

        // On the UPDATE path, Premium_Amount__c and Insurance_Start_Date__c are
        // owned exclusively by the Phase E recompute-from-children (Task 9/T9).
        // Writing them here would corrupt the canonical recomputed values.
        // On the INSERT path we still seed them so the record is non-null until
        // the recompute runs last and overwrites.
        Boolean isUpdate = (existPolicy != null);

        // Mapping decimal fields
        Map<String, String> decimalFields = new Map<String, String>{
            'NET_PREMIUM' => 'Monthly_Premium__c',
            'COMMISSION' => 'Commission__c',
            'SCHUM_BITUACH' => 'Cover_Amount__c',
            'MISPAR_HESBON' => 'Endorsement_Number__c'
        };
        if (!isUpdate) {
            decimalFields.put('PREMIUM', 'Premium_Amount__c');
        }

        // Mapping date fields. On the UPDATE path the Phase E recompute-from-
        // children (Task 9/T9) is the SOLE writer of all five policy dates below
        // (mirrors the Premium_Amount__c / Insurance_Start_Date__c rule above);
        // writing them here would corrupt the canonical recomputed values. On the
        // INSERT path we still seed them so the record is non-null until the
        // recompute runs last and overwrites.
        Map<String, String> dateFields = new Map<String, String>();
        if (!isUpdate) {
            dateFields.put('TAARICH_HITZTARFUT_MUTZAR', 'Effective_Date__c');
            dateFields.put('TAARICH_ZMAN_PIRAON', 'Expiration_Date__c');
            dateFields.put('TAARICH_PRODUKZIA', 'First_Effective_Date__c');
            dateFields.put('TAARICH_TOM_KISUY', 'Insurance_End_Date__c');
            dateFields.put('TAARICH_TCHILAT_KISUY', 'Insurance_Start_Date__c');
        }

        // Set values using helper methods
        setStringFields(policy, payloadMap, stringFields);
        setDecimalFields(policy, payloadMap, decimalFields);
        setDateFields(policy, payloadMap, dateFields);

        return policy;
    }

    public Policy_Coverage__c createCover(
        ProdukziaWrapper.Kisui coverData,
        Elementary_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        String ownerId,
        String branchCode,
        Boolean setBranchPremium
    ) {
        Policy_Coverage__c cover = new Policy_Coverage__c();
        cover.Source__c = 'Insurance Company';

        // Task 6: the row's HEADER_BRANCH lives on the coverage now that
        // different-branch rows merge into ONE EP (Task 5).
        if (String.isNotBlank(branchCode)) {
            cover.Branch__c = branchCode;
        }

        if (String.isNotBlank(account.Id)) {
            cover.Household__c = account.Id;
        } else if (String.isNotBlank(account.Batch_External_ID__c)) {
            cover.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (String.isNotBlank(contact.Id)) {
            cover.Contact__c = contact.Id;
        } else if (String.isNotBlank(contact.Batch_External_ID__c)) {
            cover.Contact__r = new Contact(
                Batch_External_ID__c = contact.Batch_External_ID__c
            );
        }

        if (String.isNotBlank(policy.Id)) {
            cover.Elementary_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Unique_Policy_Number__c)) {
            cover.Elementary_Policy__r = new Elementary_Policy__c(
                Unique_Policy_Number__c = policy.Unique_Policy_Number__c
            );
        }

        if (carrier != null) {
            cover.Carrier__c = carrier.Id;
        }

        if (ownerId != null) {
            cover.OwnerId = ownerId;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(coverData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_NISPACH_KISUY' => 'Code_Coverage_Appendix__c',
            'SHEM_KISUI_YATZRAN' => 'Name',
            'KOD_ISHUN' => 'Smoking_Status__c'
        };

        // PREMIUM removed from the blind map: per-Kisui premium is only
        // meaningful when a branch has a SINGLE Kisui (then it equals the branch
        // total — spec 2.2). SCHUM_BITUACH (sum insured) still maps.
        Map<String, String> decimalFields = new Map<String, String>{
            'SCHUM_BITUACH' => 'Insured_Amount_Cur__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_TCHILAT_KISUY' => 'Coverage_Starting_Date__c',
            'TAARICH_TOM_KISUY' => 'Coverage_Ending_Date__c'
        };

        setStringFields(cover, payloadMap, stringFields);
        setDecimalFields(cover, payloadMap, decimalFields);
        setDateFields(cover, payloadMap, dateFields);

        // Single-Kisui branch: this Kisui's PREMIUM IS the branch rec30 total.
        // Multi-Kisui branch: per-coverage premium is unrecoverable -> null.
        if (setBranchPremium && String.isNotBlank(coverData.PREMIUM)) {
            try {
                cover.Actual_Insurance_Payment_Cur__c = Decimal.valueOf(
                    coverData.PREMIUM
                );
            } catch (Exception e) {
                System.debug(
                    'Cover premium parse failed: ' + coverData.PREMIUM
                );
            }
        }

        return cover;
    }

    public Input_From_External_System__c createInput(
        String loadId,
        Elementary_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier
    ) {
        Id inputRecordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Prat')
            .getRecordTypeId();

        Input_From_External_System__c input = new Input_From_External_System__c();

        if (inputRecordTypeId != null) {
            input.RecordTypeId = inputRecordTypeId;
        }

        if (String.isNotBlank(account.Id)) {
            input.Household__c = account.Id;
        } else if (String.isNotBlank(account.Batch_External_ID__c)) {
            input.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (String.isNotBlank(contact.Id)) {
            input.Insured_Person__c = contact.Id;
        } else if (String.isNotBlank(contact.Batch_External_ID__c)) {
            input.Insured_Person__r = new Contact(
                Batch_External_ID__c = contact.Batch_External_ID__c
            );
        }

        if (String.isNotBlank(policy.Id)) {
            input.Elementary_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Unique_Policy_Number__c)) {
            // Fix 2: when the parent EP isn't yet DML-inserted (no Id), carry the
            // branch-unique Unique_Policy_Number__c so Phase E can resolve THIS
            // branch's EP. Policy_Number__c is shared by two branch-EPs and would
            // mis-link; mirror the Coverage __r pattern instead.
            input.Elementary_Policy__r = new Elementary_Policy__c(
                Unique_Policy_Number__c = policy.Unique_Policy_Number__c
            );
        }

        if (String.isNotBlank(policy.Policy_Number__c)) {
            input.Policy_Number__c = policy.Policy_Number__c;
        }

        if (String.isNotBlank(loadId)) {
            input.Load_Identifier_Lookup__c = loadId;
        }

        if (carrier != null) {
            input.Carrier__c = carrier.Id;
        }

        return input;
    }

    /**
     * Build ONE ledger Addition__c from an endorsement entry. Premium_Delta__c
     * is the entry's rec30 figure stored DIRECTLY (it is a period delta — do NOT
     * compute new-stored). Type is PREMIUM-SIGN/TOSEFET-driven (RESOLVED #2; the
     * file's STATUS field is unusable — non-discriminating across all 6 carriers):
     * tosefet 0/'' -> Initial; else delta==null -> Regular (safety fallback);
     * delta<0 -> Refund_Reversal; delta>0 -> Premium_Increase; delta==0 ->
     * Details_Change. ('Cancellation' is a manual-only value, never auto-assigned.)
     * affectedCoverageId is null for multi-Kisui branches.
     */
    public Addition__c createAddition(
        ProdukziaWrapper.Endorsement e,
        Id elementaryPolicyId,
        Id affectedCoverageId,
        String branchCode
    ) {
        Addition__c a = new Addition__c();
        a.Elementary_Policy__c = elementaryPolicyId;
        if (affectedCoverageId != null) {
            a.Affected_Coverage__c = affectedCoverageId;
        }
        if (String.isNotBlank(branchCode)) {
            a.Branch__c = branchCode;
        }

        String tosefet = String.isNotBlank(e.GIRSAT_TOSEFET)
            ? e.GIRSAT_TOSEFET.trim()
            : '0';
        a.Tosefet_Version__c = tosefet;

        Decimal delta = null;
        if (String.isNotBlank(e.PREMIUM)) {
            try {
                delta = Decimal.valueOf(e.PREMIUM);
            } catch (Exception ex) {
                System.debug('Delta parse failed: ' + e.PREMIUM);
            }
        }
        if (delta != null) {
            a.Premium_Delta__c = delta; // signed; never clamped
        }

        Boolean isInitial = (tosefet == '0' || tosefet == '');
        if (isInitial) {
            a.Addition_Type__c = 'Initial';
        } else if (delta == null) {
            a.Addition_Type__c = 'Regular'; // safety fallback (unparseable premium)
        } else if (delta < 0) {
            a.Addition_Type__c = 'Refund_Reversal';
        } else if (delta > 0) {
            a.Addition_Type__c = 'Premium_Increase';
        } else {
            a.Addition_Type__c = 'Details_Change'; // delta == 0
        }

        a.Reason_for_Addition__c = 'Produkzia Endorsement';

        Date startD = parseFlexibleDate(e.TAARICH_TCHILAT_KISUY);
        if (startD != null) {
            a.Start_Date__c = startD;
        }
        return a;
    }

    // Helper method for setting string fields
    private void setStringFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        Map<String, Schema.SObjectField> describeMap = record.getSObjectType()
            .getDescribe()
            .fields.getMap();
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                String value = String.valueOf(payloadMap.get(key));
                if (String.isNotBlank(value)) {
                    String target = fieldMappings.get(key);
                    String targetLower = target.toLowerCase();
                    Schema.SObjectField sf = describeMap.get(targetLower);
                    if (sf == null) {
                        // Fall back to namespace-prefixed match. In a managed
                        // package context, describe map keys look like
                        // 'profin__vehicle_production_year__c' while source
                        // mappings reference the unprefixed name.
                        String suffix = '__' + targetLower;
                        for (String fieldKey : describeMap.keySet()) {
                            if (fieldKey.endsWith(suffix)) {
                                sf = describeMap.get(fieldKey);
                                break;
                            }
                        }
                    }
                    if (sf != null) {
                        Integer maxLen = sf.getDescribe().getLength();
                        if (maxLen > 0 && value.length() > maxLen) {
                            System.debug(
                                LoggingLevel.WARN,
                                'Skipping ' +
                                    target +
                                    ' (value len ' +
                                    value.length() +
                                    ' > max ' +
                                    maxLen +
                                    '): ' +
                                    value
                            );
                            continue;
                        }
                    }
                    record.put(target, value);
                }
            }
        }
    }

    private void setDecimalFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                Object rawValue = payloadMap.get(key);
                Decimal decimalValue = null;

                try {
                    if (rawValue instanceof Decimal) {
                        decimalValue = (Decimal) rawValue;
                    } else if (rawValue instanceof Integer) {
                        decimalValue = Decimal.valueOf((Integer) rawValue);
                    } else if (rawValue instanceof Long) {
                        decimalValue = Decimal.valueOf((Long) rawValue);
                    } else if (rawValue instanceof Double) {
                        decimalValue = Decimal.valueOf((Double) rawValue);
                    } else if (rawValue instanceof String) {
                        String strValue = (String) rawValue;
                        if (String.isNotBlank(strValue)) {
                            try {
                                decimalValue = Decimal.valueOf(strValue);
                            } catch (Exception e) {
                                System.debug(
                                    'Failed to convert string to Decimal: ' +
                                    strValue
                                );
                            }
                        }
                    }

                    if (decimalValue != null) {
                        record.put(fieldMappings.get(key), decimalValue);
                    }
                } catch (Exception e) {
                    System.debug(
                        'Error converting ' +
                            key +
                            ': ' +
                            rawValue +
                            ' to Decimal: ' +
                            e.getMessage()
                    );
                }
            }
        }
    }

    private void setDateFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                String value = String.valueOf(payloadMap.get(key)).trim();
                if (String.isNotBlank(value)) {
                    try {
                        Date parsedDate = parseFlexibleDate(value);
                        if (parsedDate != null) {
                            record.put(fieldMappings.get(key), parsedDate);
                        }
                    } catch (Exception e) {
                        System.debug(
                            'Error converting ' +
                                key +
                                ' value: ' +
                                value +
                                ' to Date: ' +
                                e.getMessage()
                        );
                    }
                }
            }
        }
    }

    private Date parseFlexibleDate(String input) {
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
            String year = input.substring(0, 4);
            String month = input.substring(4, 6);
            String day = input.substring(6, 8);
            try {
                return Date.newInstance(
                    Integer.valueOf(year),
                    Integer.valueOf(month),
                    Integer.valueOf(day)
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

    /**
     * Map HEADER_BRANCH code to Elementary_Policy__c Record Type DeveloperName.
     *
     * Header branch patterns (first 2 digits):
     *   03, 39       → Mandatory (חובה)
     *   07, 73       → Comprehensive (מקיף)
     *   01, 02, 12, 14, 16, 17, 24, 34 → Home (דירה)
     *   04, 40, 41   → Business (עסק)
     *   05, 50, 51, 85 → Professional Liability (אחריות מקצועית)
     *   06, 67       → Employers Liability (אחריות מעסיקים)
     *   08, 86       → Contractors (קבלנים)
     */
    public static String getRecordTypeName(String headerBranch) {
        if (String.isBlank(headerBranch) || headerBranch == 'null') {
            return 'Policy';
        }

        String prefix = headerBranch.length() >= 2
            ? headerBranch.substring(0, 2)
            : headerBranch;

        // Mandatory vehicle (חובה)
        if (prefix == '03' || prefix == '39') {
            return 'Mandatory_Only';
        }

        // Comprehensive vehicle (מקיף)
        if (
            prefix == '07' ||
            prefix == '73' ||
            prefix == '71' ||
            prefix == '74'
        ) {
            return 'Comprehensive_Only';
        }

        // Home/Structure (דירה)
        if (
            prefix == '01' ||
            prefix == '02' ||
            prefix == '12' ||
            prefix == '14' ||
            prefix == '16' ||
            prefix == '17' ||
            prefix == '24' ||
            prefix == '34' ||
            prefix == '20'
        ) {
            return 'Structure_and_Contents';
        }

        // Business (עסק)
        if (prefix == '04' || prefix == '40' || prefix == '41') {
            return 'Business';
        }

        // Professional Liability (אחריות מקצועית)
        if (
            prefix == '05' ||
            prefix == '50' ||
            prefix == '51' ||
            prefix == '85'
        ) {
            return 'Professional_Liability';
        }

        // Employers Liability (אחריות מעסיקים)
        if (prefix == '06' || prefix == '67') {
            return 'Employers_Liability';
        }

        // Contractors (קבלנים)
        if (prefix == '08' || prefix == '86') {
            return 'Contractors';
        }

        return 'Policy';
    }

    /**
     * Task 7 — Composite EP RecordType from the distinct set of branches.
     *
     * Since multiple branch rows now MERGE into ONE Elementary_Policy__c (Task 5),
     * the RecordType must be derived from the SET of branches the EP spans, not a
     * single branch. Each HEADER_BRANCH numeric code is classified to a coarse
     * branch FAMILY token via its 2-digit prefix; the distinct family set is then
     * mapped to one composite RecordType DeveloperName.
     *
     * Family prefixes are seeded from the parser's _get_record_type
     * (produkzia_wrapper.py). NOTE: the parser collapses all "דירה" prefixes into
     * one bucket, but for composite RTs we split the home/property bucket into
     * Structure (מבנה: 01,02,12,14,20,24,27,28,34,72) vs Contents (תכולה: 16,17)
     * so {מבנה,תכולה} can resolve to Structure_and_Contents.
     *
     * Returns null for prefixes that have no composite-RT family (Business,
     * Professional/Employers Liability, Contractors, Engineering, Cargo, Travel,
     * etc.) — those degrade to the 'Policy' fallback in getCompositeRecordTypeName.
     */
    private static String branchFamily(String headerBranch) {
        if (String.isBlank(headerBranch) || headerBranch == 'null') {
            return null;
        }
        String p = headerBranch.length() >= 2
            ? headerBranch.substring(0, 2)
            : headerBranch;

        // רכב חובה (Mandatory vehicle)
        if (p == '03' || p == '39' || p == '31') {
            return 'Mandatory';
        }
        // רכב מקיף (Comprehensive vehicle)
        if (
            p == '07' ||
            p == '73' ||
            p == '71' ||
            p == '74' ||
            p == '78' ||
            p == '79'
        ) {
            return 'Comprehensive';
        }
        // צד ג (Third party)
        if (p == '32' || p == '38' || p == '83') {
            return 'Third_Party';
        }
        // דירה — מבנה (Structure)
        if (
            p == '01' ||
            p == '02' ||
            p == '12' ||
            p == '14' ||
            p == '20' ||
            p == '24' ||
            p == '27' ||
            p == '28' ||
            p == '34' ||
            p == '72'
        ) {
            return 'Structure';
        }
        // דירה — תכולה (Contents)
        if (p == '16' || p == '17') {
            return 'Contents';
        }
        // No composite-RT family for עסק / אחריות / קבלנים / הנדסי / מטענים /
        // נסיעות — caller degrades to 'Policy'.
        return null;
    }

    /**
     * Map the DISTINCT set of HEADER_BRANCH codes on an EP to ONE composite
     * RecordType DeveloperName. Only DeveloperNames that EXIST on
     * Elementary_Policy__c are emitted; any unknown / non-composable combination
     * (including an empty / all-unmapped set) falls back to 'Policy'.
     *
     * Emitted RTs (all confirmed present under
     * objects/Elementary_Policy__c/recordTypes/):
     *   Mandatory_Only, Comprehensive_Only, Structure_Only, Contents_Only,
     *   Third_Party_Only, Mandatory_and_Comprehensive, Mandatory_and_Third_Party,
     *   Structure_and_Contents, Policy.
     */
    public static String getCompositeRecordTypeName(Set<String> branchCodes) {
        Set<String> fams = new Set<String>();
        if (branchCodes != null) {
            for (String c : branchCodes) {
                String f = branchFamily(c);
                if (f != null) {
                    fams.add(f);
                }
            }
        }
        return compositeRtFromFamilies(fams);
    }

    /**
     * Resolve ONE branch's composite-RT family, PREFERRING the parser's Hebrew
     * RECORD_TYPE (authoritative, carrier-agnostic) and falling back to the
     * numeric HEADER_BRANCH prefix only when the Hebrew type is blank/unknown.
     *
     * Motivation: the numeric prefix map cannot disambiguate carriers that code
     * רכב חובה (Mandatory) under a 73x prefix the map claims for רכב מקיף
     * (Comprehensive) — e.g. Shomera 739=חובה vs 730=מקיף, which collapsed an
     * EP that should be Mandatory_and_Comprehensive down to Comprehensive_Only.
     * The Hebrew RECORD_TYPE the parser already emits per branch resolves it.
     */
    public static String resolveFamily(
        String recordTypeHebrew,
        String branchCode
    ) {
        String fam = familyFromHebrew(recordTypeHebrew);
        return (fam != null) ? fam : branchFamily(branchCode);
    }

    /**
     * The MOTOR premium-breakdown family (Mandatory / Comprehensive / Third_Party)
     * for a branch, derived ONLY from the Hebrew RECORD_TYPE motor tokens
     * (חובה / מקיף / צד ג). Returns null for everything else.
     *
     * Unlike resolveFamily, this DELIBERATELY does NOT consult the numeric
     * branchFamily fallback: the 2-digit branch-code prefix over-matches non-motor
     * branches whose code happens to start with a motor prefix — e.g. דירה 388→38
     * (Third_Party), הכל בה לעסקים 390→39 (Mandatory), הנדסי 032→03 (Mandatory),
     * אחר 071→07 (Comprehensive). Those are home / business / engineering / other
     * lines, NOT vehicle insurance, and must never populate the motor breakdown
     * fields. The Hebrew token (which familyFromHebrew returns null for on those
     * branches) is the authoritative motor signal. Structure / Contents families
     * also return null here — they are not motor sub-coverages.
     */
    public static String motorBreakdownFamily(String recordTypeHebrew) {
        String fam = familyFromHebrew(recordTypeHebrew);
        if (
            fam == 'Mandatory' ||
            fam == 'Comprehensive' ||
            fam == 'Third_Party'
        ) {
            return fam;
        }
        return null;
    }

    /**
     * Map a Hebrew RECORD_TYPE (parser _get_record_type output) to a composite-RT
     * family, or null when it carries no recognisable family token (caller then
     * falls back to the numeric branch code). חובה is tested before מקיף so a
     * compulsory-motor branch wins over a colliding numeric Comprehensive prefix.
     */
    @TestVisible
    private static String familyFromHebrew(String recordTypeHebrew) {
        if (String.isBlank(recordTypeHebrew)) {
            return null;
        }
        if (recordTypeHebrew.contains('חובה')) {
            return 'Mandatory';
        }
        if (recordTypeHebrew.contains('מקיף')) {
            return 'Comprehensive';
        }
        if (recordTypeHebrew.contains('צד ג')) {
            return 'Third_Party';
        }
        if (recordTypeHebrew.contains('תכולה')) {
            return 'Contents';
        }
        if (recordTypeHebrew.contains('מבנה')) {
            return 'Structure';
        }
        return null;
    }

    /**
     * Map a DISTINCT set of composite-RT FAMILIES (Mandatory, Comprehensive,
     * Third_Party, Structure, Contents) to ONE composite RecordType
     * DeveloperName. Empty / non-composable combinations fall back to 'Policy'.
     */
    public static String compositeRtFromFamilies(Set<String> fams) {
        if (fams == null || fams.isEmpty()) {
            return 'Policy';
        }
        if (fams.size() == 1) {
            String only = new List<String>(fams)[0];
            if (only == 'Mandatory') {
                return 'Mandatory_Only';
            }
            if (only == 'Comprehensive') {
                return 'Comprehensive_Only';
            }
            if (only == 'Structure') {
                return 'Structure_Only';
            }
            if (only == 'Contents') {
                return 'Contents_Only';
            }
            if (only == 'Third_Party') {
                return 'Third_Party_Only';
            }
            return 'Policy';
        }
        // Two-family composites (only those backed by an existing RecordType).
        if (
            fams.size() == 2 &&
            fams.contains('Mandatory') &&
            fams.contains('Comprehensive')
        ) {
            return 'Mandatory_and_Comprehensive';
        }
        if (
            fams.size() == 2 &&
            fams.contains('Mandatory') &&
            fams.contains('Third_Party')
        ) {
            return 'Mandatory_and_Third_Party';
        }
        if (
            fams.size() == 2 &&
            fams.contains('Structure') &&
            fams.contains('Contents')
        ) {
            return 'Structure_and_Contents';
        }
        return 'Policy';
    }

    /**
     * Map Hebrew RECORD_TYPE value (from JSON) to SF RecordType DeveloperName.
     * The Python parser sets RECORD_TYPE in Hebrew based on the policy type.
     */
    public static String getRecordTypeDevName(String hebrewType) {
        if (String.isBlank(hebrewType)) {
            return 'Policy';
        }

        Map<String, String> hebrewToDevName = new Map<String, String>{
            'רכב חובה' => 'Mandatory_Only',
            'רכב מקיף' => 'Comprehensive_Only',
            'דירה' => 'Structure_and_Contents',
            'עסק' => 'Business',
            'אחריות מקצועית' => 'Professional_Liability',
            'אחריות מעבידים' => 'Employers_Liability',
            'קבלנים' => 'Contractors',
            'צד ג' => 'Third_Party_Only',
            'דירה משכנתא' => 'Structure_with_Mortgage',
            'תכולה' => 'Contents_Only',
            'הנדסי' => 'Policy',
            'מטענים' => 'Policy',
            'נסיעות לחול' => 'Policy',
            'אחר' => 'Policy'
        };

        String devName = hebrewToDevName.get(hebrewType);
        return (devName != null) ? devName : 'Policy';
    }
}