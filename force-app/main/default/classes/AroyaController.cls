public class AroyaController implements Queueable, Database.AllowsCallouts {
    public AroyaWrapper.BalancePayload balancePayload;
    AroyaWrapper.InsightPayload insightPayload;
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

    public AroyaController(
        AroyaWrapper.BalancePayload balancePayload,
        AroyaWrapper.InsightPayload insightPayload
    ) {
        this.balancePayload = balancePayload;
        this.insightPayload = insightPayload;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    public void execute(QueueableContext context) {
        if (balancePayload != null) {
            Load_Identifier__c log = AroyaWrapper.getLog(balancePayload.loadId);
            if (log == null) {
                return;
            }
            AroyaBalance__c balance = handleBalance(balancePayload, log);
            if (balance.Id == null) {
                Database.insert(balance);
            } else {
                Database.update(balance);
            }
        }

        if (insightPayload != null) {
            handleInsight(insightPayload);
        }

        return;
    }

    private AroyaBalance__c handleBalance(
        AroyaWrapper.BalancePayload balance,
        Load_Identifier__c log
    ) {
        if (balance == null) {
            return null;
        }

        // Try to find existing balance record by Load_Identifier__c
        AroyaBalance__c balanceRecord;

        List<AroyaBalance__c> balanceList = [
            SELECT
                Pension_Cur__c,
                Insurance_Cur__c,
                Provident_Funds_Cur__c,
                Advanced_Study_Cur__c,
                Prat_Cur__c,
                Total_Cur__c,
                Widower_Cur__c,
                Life_Cur__c,
                Work_Ability_Cur__c,
                Mortgage_Cur__c,
                Capital_Accumulation_Foreca_Wiout_Pr_Cur__c,
                Cumulative_Forecast_With_Premium_Cur__c,
                Total_Accumulation_Cur__c,
                Child_Cur__c,
                Old_Age_Cur__c,
                Mobility_Opportunity_Cur__c,
                Accumulation_Cur__c
            FROM AroyaBalance__c
            WHERE Load_Identifier__c = :log.Id
        ];

        if (!balanceList.isEmpty()) {
            balanceRecord = balanceList[0];
        } else {
            balanceRecord = new AroyaBalance__c();
            balanceRecord.Load_Identifier__c = log.Id;
            balanceRecord.Insured_Person__c = log.Insured_Person__c;
            balanceRecord.Finance_Consult__c = log.Potential__c;
        }
        String balanceName = '';

        List<Finance_Consult__c> leads = [
            SELECT Id, First_Name__c, Last_Name__c
            FROM Finance_Consult__c
            WHERE Id = :log.Potential__c
            LIMIT 1
        ];
        List<Contact> clients = [
            SELECT Id, Name
            FROM Contact
            WHERE Id = :log.Insured_Person__c
            LIMIT 1
        ];

        if (!leads.isEmpty()) {
            Finance_Consult__c lead = leads[0];
            balanceName =
                'ריכוז יתרות עבור ' +
                lead.First_Name__c +
                ' ' +
                lead.Last_Name__c;
        } else if (!clients.isEmpty()) {
            Contact client = clients[0];
            balanceName = 'ריכוז יתרות עבור ' + client.Name;
        }

        balanceRecord.Name = balanceName;

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(balance)
        );

        Map<String, String> decimalFields = new Map<String, String>{
            'Zikna' => 'Old_Age_Cur__c',
            'Alman' => 'Widower_Cur__c',
            'Yeled' => 'Child_Cur__c',
            'Haim' => 'Life_Cur__c',
            'Mashkanta' => 'Mortgage_Cur__c',
            'Kosher' => 'Work_Ability_Cur__c',
            'Pensya' => 'Pension_Cur__c',
            'Bituach' => 'Insurance_Cur__c',
            'Gemel' => 'Provident_Funds_Cur__c',
            'Hishtalmut' => 'Advanced_Study_Cur__c',
            'Prat' => 'Prat_Cur__c',
            'Total' => 'Total_Cur__c'
        };

        setDecimalFields(balanceRecord, payloadMap, decimalFields);
        return balanceRecord;
    }

    private void handleInsight(AroyaWrapper.InsightPayload insight) {
        if (insight == null || insight.recordId == null) {
            return;
        }
        Contact contact;
        Finance_Consult__c finance;

        List<Contact> contacts = [
            SELECT Id, Name, National_ID__c
            FROM Contact
            WHERE Id = :insight.recordId
        ];
        List<Finance_Consult__c> finances = [
            SELECT Id, Name, National_ID_Vat_Number__c, Insured_Person__c
            FROM Finance_Consult__c
            WHERE Id = :insight.recordId
        ];

        if (!contacts.isEmpty()) {
            contact = contacts[0];
        }
        if (!finances.isEmpty()) {
            finance = finances[0];
        }

        List<Insight__c> insightsRecordsToDelete = [
            SELECT Id, Name, Finance_Consult__c, Insured_Person__c
            FROM Insight__c
            WHERE
                Finance_Consult__c = :insight.recordId
                OR Insured_Person__c = :insight.recordId
        ];

        if (!insightsRecordsToDelete.isEmpty()) {
            Database.delete(insightsRecordsToDelete);
        }

        List<Insight__c> insightsRecords = new List<Insight__c>();

        Id policyInsightRecordTypeId = Schema.SObjectType.Insight__c.getRecordTypeInfosByDeveloperName()
            .get('Policy_Recommendation')
            .getRecordTypeId();

        Id additionalInsightRecordTypeId = Schema.SObjectType.Insight__c.getRecordTypeInfosByDeveloperName()
            .get('Additional_Recommendation')
            .getRecordTypeId();

        if (insight.policies != null && !insight.policies.isEmpty()) {
            Set<String> policiesNumbers = new Set<String>();
            for (AroyaWrapper.Policy p : insight.policies) {
                if (p.policy_number != null) {
                    policiesNumbers.add(p.policy_number);
                }
            }
            Map<String, Life_Policy__c> policiesByExternalId = new Map<String, Life_Policy__c>();
            Map<String, Life_Policy__c> existingPolicies = new Map<String, Life_Policy__c>(
                [
                    SELECT Id, Batch_External_ID__c, Policy_Number__c
                    FROM Life_Policy__c
                    WHERE Policy_Number__c IN :policiesNumbers
                ]
            );
            for (Life_Policy__c pol : existingPolicies.values()) {
                policiesByExternalId.put(pol.Policy_Number__c, pol);
            }
            for (AroyaWrapper.Policy p : insight.policies) {
                Insight__c insightRecord = new Insight__c();
                if (p.policy_number == null) {
                    continue;
                }
                if (contact != null) {
                    insightRecord.Insured_Person__c = contact.Id;
                }
                if (finance != null) {
                    insightRecord.Finance_Consult__c = finance.Id;
                    if (finance.Insured_Person__c != null) {
                        insightRecord.Insured_Person__c = finance.Insured_Person__c;
                    }
                }

                insightRecord.RecordTypeId = (policyInsightRecordTypeId != null)
                    ? policyInsightRecordTypeId
                    : null;
                Life_Policy__c existPolicy = policiesByExternalId.get(
                    p.policy_number
                );
                if (existPolicy != null) {
                    insightRecord.Life_Policy__c = existPolicy.Id;
                } else {
                    insightRecord.Non_Existent_Policy_Number__c = p.policy_number;
                }
                insightRecord.Recommendation__c = (p.recommendation != null &&
                    !p.recommendation.isEmpty())
                    ? String.join(p.recommendation, '\n')
                    : null;

                Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
                    JSON.serialize(p)
                );
                Map<String, String> decimalFields = new Map<String, String>{
                    'saving' => 'Saving__c'
                };
                setDecimalFields(insightRecord, payloadMap, decimalFields);
                if (insightRecord != null) {
                    insightsRecords.add(insightRecord);
                }
            }
        }

        if (insight.additions != null && !insight.additions.isEmpty()) {
            for (AroyaWrapper.Addition a : insight.additions) {
                Insight__c insightRecord = new Insight__c();
                if (a.recommendation == null) {
                    continue;
                }
                if (contact != null) {
                    insightRecord.Insured_Person__c = contact.Id;
                }
                if (finance != null) {
                    insightRecord.Finance_Consult__c = finance.Id;
                    if (finance.Insured_Person__c != null) {
                        insightRecord.Insured_Person__c = finance.Insured_Person__c;
                    }
                }
                insightRecord.RecordTypeId = (additionalInsightRecordTypeId !=
                    null)
                    ? additionalInsightRecordTypeId
                    : null;
                insightRecord.Product_Name__c = (a.product_name != null)
                    ? a.product_name
                    : null;
                insightRecord.Recommendation__c = (a.recommendation != null)
                    ? a.recommendation
                    : null;
                Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
                    JSON.serialize(a)
                );
                Map<String, String> decimalFields = new Map<String, String>{
                    'annualy_fee' => 'Saving__c'
                };
                setDecimalFields(insightRecord, payloadMap, decimalFields);
                if (insightRecord != null) {
                    insightsRecords.add(insightRecord);
                }
            }
        }

        if (insightsRecords != null && !insightsRecords.isEmpty()) {
            System.Debug('insightsRecords.Size(): ' + insightsRecords.Size());
            System.Debug('insightsRecords: ' + insightsRecords);
            Database.SaveResult[] sr = Database.insert(
                insightsRecords,
                /* allOrNone */ false
            );
            Integer ok = 0, fail = 0;
            for (Integer i = 0; i < sr.size(); i++) {
                if (sr[i].isSuccess()) {
                    ok++;
                } else {
                    fail++;
                    for (Database.Error e : sr[i].getErrors()) {
                        System.debug(
                            'Insight insert failed @index ' +
                                i +
                                ' : ' +
                                e.getMessage()
                        );
                    }
                    System.debug(
                        'Failing record snapshot: ' + insightsRecords[i]
                    );
                }
            }
            System.debug('Inserted: ' + ok + ',Failed: ' + fail);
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
                    System.debug(
                        '🔍 Key: ' +
                            key +
                            ', Raw Value: ' +
                            rawValue +
                            ', Type: ' +
                            rawValue
                    );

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
}