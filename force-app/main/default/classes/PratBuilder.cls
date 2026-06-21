public class PratBuilder {
    public List<SObject> deleteRelatedPolicyChildren(Id policyId) {
        // For each object, delete all with this policy as parent
        List<SObject> toDelete = new List<SObject>();
        toDelete.addAll(
            [SELECT Id FROM Policy_Coverage__c WHERE Life_Policy__c = :policyId]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Insured_Person_on_Policy__c
                WHERE Life_Policy__c = :policyId
            ]
        );
        return toDelete;
    }

    public Insured_Person_on_Policy__c createInsuredPersonOnPolicy(
        Life_Policy__c policy,
        Contact contact
    ) {
        Insured_Person_on_Policy__c record = new Insured_Person_on_Policy__c();

        if (String.isNotBlank(policy.Id)) {
            record.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            record.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (String.isNotBlank(contact.Id)) {
            record.Insured_Person__c = contact.Id;
        } else if (String.isNotBlank(contact.Batch_External_ID__c)) {
            record.Insured_Person__r = new Contact(
                Batch_External_ID__c = contact.Batch_External_ID__c
            );
        }

        return record;
    }

    public Account createAccount(
        ProdukziaWrapper.YeshutLakoach lakoach,
        String ownerId,
        String profitCenterId
    ) {
        Account acc = new Account();
        Id householdRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        acc.RecordTypeId = householdRecordTypeId;

        if (ownerId != null) {
            acc.OwnerId = ownerId;
        }
        if (profitCenterId != null) {
            acc.Profit_Center__c = profitCenterId;
        }

        if (lakoach.SHEM_PRATI != null && lakoach.SHEM_MISHPACHA != null) {
            acc.Name =
                lakoach.SHEM_MISHPACHA +
                ' ' +
                lakoach.SHEM_PRATI +
                ' - משק בית';
        }

        if (lakoach.MISPAR_ZIHUY_LAKOACH != null) {
            acc.National_ID__c = lakoach.MISPAR_ZIHUY_LAKOACH;
            acc.Batch_External_ID__c = lakoach.MISPAR_ZIHUY_LAKOACH;
        }

        return acc;
    }

    public Contact createContact(
        ProdukziaWrapper.YeshutMevutach mevutah,
        Account account,
        String ownerId,
        String profitCenterId,
        String sellRepId
    ) {
        Contact insured = new Contact();
        Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();

        if (ownerId != null) {
            insured.OwnerId = ownerId;
        }

        if (profitCenterId != null) {
            insured.Profit_Center__c = profitCenterId;
        }

        if (sellRepId != null) {
            insured.Sell_Rep__c = sellRepId;
        }

        if (clientRecordTypeId != null) {
            insured.RecordTypeId = clientRecordTypeId;
        }

        if (account.Id != null) {
            insured.Household__c = account.Id;
            insured.AccountId = account.Id;
        } else {
            insured.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
            insured.Account = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (mevutah.MISPAR_ZIHUY_LAKOACH != null) {
            insured.Batch_External_ID__c = mevutah.MISPAR_ZIHUY_LAKOACH;
            insured.National_ID__c = mevutah.MISPAR_ZIHUY_LAKOACH;
        }

        if (mevutah.MISPAR_TELEPHONE_KAVI != null) {
            insured.MobilePhone = String.ValueOf(mevutah.MISPAR_TELEPHONE_KAVI);
            insured.Mobile__c = String.ValueOf(mevutah.MISPAR_TELEPHONE_KAVI);
        }

        if (mevutah.E_MAIL != null) {
            insured.Email = String.ValueOf(mevutah.E_MAIL);
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(mevutah)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'SHEM_PRATI' => 'FirstName',
            'SHEM_MISHPACHA' => 'LastName',
            'MIN' => 'Gender__c',
            'SHEM_YISHUV' => 'MailingCity',
            'SHEM_RECHOV' => 'MailingStreet',
            'MIKUD' => 'MailingPostalCode'
        };

        // Mapping decimal fields
        Map<String, String> decimalFields = new Map<String, String>{};
        //'MISPAR_BAIT' => 'House_Number__c'

        // Mapping date fields
        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_LEYDA' => 'Birthdate'
        };

        // Set values using helper methods
        setStringFields(insured, payloadMap, stringFields);
        setDecimalFields(insured, payloadMap, decimalFields);
        setDateFields(insured, payloadMap, dateFields);

        return insured;
    }

    public Life_Policy__c createPolicy(
        ProdukziaWrapper.PolicyPayload payloadObj,
        Account account,
        Contact contact,
        Life_Policy__c existPolicy,
        Account carrier,
        Map<String, Agent_Number__c> agentsByAgentNumber,
        String ownerId,
        String profitCenterId,
        String sellRepId
    ) {
        String policyName = '';
        String policyRecordTypeName = '';
        String agentNumber;

        String recordTypeDeveloperName = payloadObj.SUG_MUTZAR_PENSIONI;
        if (
            String.isBlank(recordTypeDeveloperName) ||
            !Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .containsKey(recordTypeDeveloperName)
        ) {
            recordTypeDeveloperName = 'Health';
        }
        Id policyRecordTypeId = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get(recordTypeDeveloperName)
            .getRecordTypeId();

        if (
            policyRecordTypeId != null &&
            Schema.SObjectType.Life_Policy__c.getRecordTypeInfosById()
                .containsKey(policyRecordTypeId)
        ) {
            policyRecordTypeName = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosById()
                .get(policyRecordTypeId)
                .getName();
        }

        Boolean hasName = !String.isBlank(
            String.valueOf(payloadObj.SHEM_TOCHNIT)
        );
        if (hasName) {
            policyName = payloadObj.SHEM_TOCHNIT;
        } else if (!String.isBlank(policyRecordTypeName)) {
            policyName = policyRecordTypeName;
        }

        Life_Policy__c policy = (existPolicy != null)
            ? existPolicy
            : new Life_Policy__c();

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

        // Link Account (Household) and Contact (Insured Person)
        policy.Source__c = 'Insurance Company';

        if (agentNumberRecord != null) {
            policy.Agent_Code_In_Carrier__c = String.valueOf(
                agentNumberRecord.Agent_Number_in_the_Insure__c
            );
            policy.Agent__c = agentNumberRecord.Contact_Person_Joint_Agent_Name__c;
            // Sell_Rep__c is optional — and the SOQL that loads existPolicy
            // and agentNumberRecord doesn't always include the field.
            // Reading a non-queried field throws SObjectException, which
            // would otherwise abort the whole policy build for what is
            // just a missing optional value. getPopulatedFieldsAsMap()
            // lets un-queried Sell_Rep__c / Agent__c degrade silently.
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
        } else {
            policy.Agent_Code_In_Carrier__c = payloadObj.MPR_MEFITZ_BE_YATZRAN;
        }

        if (carrier != null) {
            policy.Carrier__c = carrier.Id;
        }

        if (policyRecordTypeId != null) {
            policy.RecordTypeId = policyRecordTypeId;
        }

        if (String.isNotBlank(account.Id)) {
            if (policy.Household__c == null) {
                policy.Household__c = account.Id;
            } else {
                if (
                    policy.Household__r.National_ID__c != account.National_ID__c
                ) {
                    policy.Household__c = account.Id;
                }
            }
        } else if (String.isNotBlank(account.Batch_External_ID__c)) {
            if (policy.Household__c == null) {
                policy.Household__r = new Account(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(contact.Id)) {
            if (policy.Insured_Person__c == null) {
                policy.Insured_Person__c = contact.Id;
            } else {
                if (
                    policy.Insured_Person__r.National_ID__c !=
                    contact.National_ID__c
                ) {
                    policy.Insured_Person__c = contact.Id;
                }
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
            policy.Batch_External_ID__c = payloadObj.MISPAR_POLISA_NAKI;
            policy.Policy_Number_Normalized__c = payloadObj.MISPAR_POLISA_NAKI;
        }

        // Convert payloadObj to a Map<String, Object>
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(payloadObj)
        );

        policy.Name = (policyName != null) ? policyName : '';

        // Mapping string fields
        Map<String, String> stringFields = new Map<String, String>{
            'SHEM_TOCHNIT' => 'Program_Name__c',
            'MISGERET_MAS' => 'Tax_Framework_Code__c',
            'SUG_POLISA' => 'Policy_Type__c',
            'STATUS_POLISA_O_CHESHBON' => 'Policy_Status__c',
            'KOD_HISHUV' => 'Calculation_Type__c',
            'TADIRUT_TASHLOM' => 'Payment_Period__c',
            'KOD_HAZMADA' => 'Attachment_Type__c',
            'KOD_MESHALEM_POLISA' => 'Policy_Payer_Type__c',
            'KOD_BAALOT' => 'Ownership_Type__c'
        };

        // Mapping decimal fields
        Map<String, String> decimalFields = new Map<String, String>{
            'HODESH_BASIS_TASHLOM' => 'Payment_Base_Month__c',
            'KOD_BANK_MEYUHAD' => 'Special_Bank_Code__c',
            'Mislaka_Number__c' => 'Mislaka_Number__c',
            'PREMIUM' => 'Premium__c',
            'AHUZ_PIDION_MEYUHAD' => 'Special_Redemption_Percentage__c',
            'MASKORET_MEVUTAH_SECONDARY' => 'Secondary_Insured_Salary__c',
            'YOM_GVIA' => 'Collection_Day__c',
            'GOREM_POLISA' => 'Policy_Factor__c'
        };

        // Mapping date fields
        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_IDKUN_STATUS' => 'Date_Status_Updated__c',
            'TAARICH_HITZTARFUT_MUTZAR' => 'First_Joining_Date__c',
            'TAARICH_HITZTARFUT_MUTZAR' => 'Product_Accession_Date__c',
            'TAARICH_NECHONUT' => 'Produkzia_Date__c',
            'TAARICH_NECHONUT' => 'Data_Validity_Date__c'
        };

        // Set values using helper methods
        setStringFields(policy, payloadMap, stringFields);
        setDecimalFields(policy, payloadMap, decimalFields);
        setDateFields(policy, payloadMap, dateFields);

        Map<String, String> additionalDateFields = new Map<String, String>{
            'TAARICH_HITZTARFUT_MUTZAR' => 'First_Joining_Date__c',
            'TAARICH_NECHONUT' => 'Produkzia_Date__c'
        };
        setDateFields(policy, payloadMap, additionalDateFields);

        policy.Produkzia_Loading_Date__c = Date.today();

        return policy;
    }

    public Policy_Coverage__c createCover(
        ProdukziaWrapper.Kisui coverData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        String ownerId
    ) {
        Policy_Coverage__c cover = new Policy_Coverage__c();
        cover.Source__c = 'Insurance Company';

        if (String.isNotBlank(account.Id)) {
            cover.Household__c = account.Id;
        } else if (String.isNotBlank(account.Batch_External_ID__c)) {
            cover.Household__r = new Account(
                Batch_External_ID__c = contact.Batch_External_ID__c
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
            cover.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            cover.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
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

        Map<String, String> decimalFields = new Map<String, String>{
            'PREMIUM' => 'Actual_Insurance_Payment_Cur__c',
            'GIRSAT_TAARIFIM' => 'GIRSAT_TAARIFIM',
            'KOD_BAHLOT' => 'Ownership_Code__c',
            'GIL_KNISA' => 'Entry_Age__c',
            'SCHUM_BITUACH' => 'Insured_Amount_Cur__c',
            'SCHUM_LEMIKRE_MAVAT' => 'Insured_Amount_For_Death_Cur__c',
            'SHIUR_PREMIUM_LELO_TOSAFOT' => 'Premium_Rate_without_Additions_Per__c',
            'SHIUR_PREMIUM_SACH' => 'Total_Premium_Rate_Per__c',
            'PREMIUM_SHNATIT_SACH' => 'Total_Annual_Premium_Cur__c',
            'MESHECH_BITUH_BESHANIM' => 'Insurance_Duration_In_Years__c',
            'MESHECH_TASHLUM_PREMIUM_BESHANIM' => 'Premium_Payment_Duration_In_Years__c',
            'KOD_MESHALEM_HATAARIF' => 'Rate_Payer_Code__c',
            'TKUFAT_HAMARA_BESHANIM' => 'Conversion_Period_In_Years__c',
            'TOSEFET_REFUIT_BEAHUZIM' => 'Medical_Addition_In_Percentages_Per__c',
            'SHIUER_TOSEFET_MIKTZOIT' => 'Professional_Addition_Rate_Per__c',
            'AHUZ_RIBIT_LEHISACHON' => 'Professional_Addition_Rate_Per__c',
            'SCHUM_LEGIMLAOT' => 'Amount_For_Pensions_Cur__c',
            'SCHUM_BITUH_HONI' => 'Capital_Insurance_Amount_Cur__c',
            'STATUS' => 'Status__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_TCHILAT_KISUY' => 'Coverage_Starting_Date__c',
            'TAARICH_TOM_KISUY' => 'Coverage_Ending_Date__c',
            'TAARICH_STATUS' => 'Status_Date__c',
            'TAARICH_PRODUKZIA_SHEBO_NIFTAH_TAARIF' => 'Produkzia_Date_on_When_Tariff_is_Opened__c'
        };

        // Set values using helper methods
        setStringFields(cover, payloadMap, stringFields);
        setDecimalFields(cover, payloadMap, decimalFields);
        setDateFields(cover, payloadMap, dateFields);

        return cover;
    }

    public Input_From_External_System__c createInput(
        String loadId,
        Life_Policy__c policy,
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

        // Link Household (Account)
        if (String.isNotBlank(account.Id)) {
            input.Household__c = account.Id;
        } else if (String.isNotBlank(account.Batch_External_ID__c)) {
            input.Household__r = new Account(
                Batch_External_ID__c = contact.Batch_External_ID__c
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
            input.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            input.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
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

    // Helper method for setting string fields
    // Parser sentinel values that must not be written to restricted picklists.
    // The parser emits these when a field could not be resolved; null is the
    // correct representation for "unknown" on a restricted picklist. Expand
    // this set when new sentinels are observed in carrier files.
    private static final Set<String> PARSER_SENTINELS = new Set<String>{
        'unknown', 'n/a', 'na', 'none', 'null', 'undefined', '-', '--', '---', 'other'
    };

    private void setStringFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                String value = String.valueOf(payloadMap.get(key));
                if (String.isNotBlank(value) &&
                    !PARSER_SENTINELS.contains(value.toLowerCase())) {
                    record.put(fieldMappings.get(key), value);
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
                        // ✅ Already a Decimal, assign directly
                        decimalValue = (Decimal) rawValue;
                    } else if (rawValue instanceof Integer) {
                        // ✅ Convert Integer to Decimal
                        decimalValue = Decimal.valueOf((Integer) rawValue);
                    } else if (rawValue instanceof Long) {
                        // ✅ Convert Long to Decimal
                        decimalValue = Decimal.valueOf((Long) rawValue);
                    } else if (rawValue instanceof Double) {
                        // ✅ Convert Double to Decimal
                        decimalValue = Decimal.valueOf((Double) rawValue);
                    } else if (rawValue instanceof String) {
                        String strValue = (String) rawValue;
                        if (String.isNotBlank(strValue)) {
                            try {
                                // ✅ Convert valid numeric string to Decimal
                                decimalValue = Decimal.valueOf(strValue);
                            } catch (Exception e) {
                                System.debug(
                                    '🚨 Failed to convert string to Decimal: ' +
                                    strValue
                                );
                            }
                        }
                    } else {
                        // 🚨 Unsupported data type
                        System.debug(
                            '⚠️ Unsupported type for key ' +
                                key +
                                ': ' +
                                rawValue +
                                ' (Type: ' +
                                rawValue +
                                ')'
                        );
                    }

                    // 🔹 Assign value only if conversion was successful
                    if (decimalValue != null) {
                        record.put(fieldMappings.get(key), decimalValue);
                    } else {
                        System.debug(
                            '⚠️ Skipping key ' +
                                key +
                                ' due to invalid or null conversion.'
                        );
                    }
                } catch (Exception e) {
                    System.debug(
                        '🚨 Error converting ' +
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

    // Helper method for setting date fields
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
                                ' Object field: ' +
                                fieldMappings.get(key) +
                                'value: ' +
                                value +
                                ' to Date: ' +
                                e.getMessage()
                        );
                    }
                }
            }
        }
    }

    // Flexible date parser supporting multiple formats
    private Date parseFlexibleDate(String input) {
        if (String.isBlank(input)) {
            return null;
        }

        input = input.trim();

        // 1. Native Salesforce format yyyy-MM-dd
        try {
            Date d = Date.valueOf(input);
            // Skip clearly invalid historical or future-dummy dates
            if (d.year() < 1900 || d.year() > 2100) {
                return null;
            }
            return d;
        } catch (Exception ex) {
            // ignore and try other formats
        }

        // 2. yyyymmdd format (e.g. 20291129)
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
                System.debug(
                    'Failed parsing yyyymmdd date: ' +
                        input +
                        ' -> ' +
                        ex.getMessage()
                );
            }
        }

        // 3. dd/MM/yyyy or dd-MM-yyyy  (e.g. 29/11/2029 or 29-11-2029)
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
                System.debug(
                    'Failed parsing dd/MM/yyyy date: ' +
                        input +
                        ' -> ' +
                        ex.getMessage()
                );
            }
        }

        // 4. MM/dd/yyyy or MM-dd-yyyy (e.g. 11/29/2029 or 11-29-2029)
        if (
            Pattern.matches(
                '^(0[1-9]|1[0-2])[/\\-](0[1-9]|[12][0-9]|3[01])[/\\-]\\d{4}$',
                input
            )
        ) {
            String[] parts = input.contains('/')
                ? input.split('/')
                : input.split('-');
            try {
                return Date.newInstance(
                    Integer.valueOf(parts[2]),
                    Integer.valueOf(parts[0]),
                    Integer.valueOf(parts[1])
                );
            } catch (Exception ex) {
                System.debug(
                    'Failed parsing MM/dd/yyyy date: ' +
                        input +
                        ' -> ' +
                        ex.getMessage()
                );
            }
        }

        // 5. No valid format found
        return null;
    }
}