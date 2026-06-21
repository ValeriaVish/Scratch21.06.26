public class InsightsController implements Queueable, Database.AllowsCallouts {
    public InsightsPayload insight;
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

    public InsightsController(InsightsPayload insight) {
        this.insight = insight;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    public void execute(QueueableContext context) {
        Load_Identifier__c log = AroyaWrapper.getLog(insight.loadId);
        if (log == null) {
            return;
        }
        System.Debug('Log: ' + log);
        List<AroyaInsight__c> insightsRecomendation = handleInsightsRecomendation(
            log
        );
        List<AroyaInsight__c> policiesRecomendations = handleInsightsPoliciesRecomendation(
            log
        );
        if (!insightsRecomendation.isEmpty()) {
            Database.insert(insightsRecomendation);
        }
        if (!policiesRecomendations.isEmpty()) {
            Database.insert(policiesRecomendations);
        }
    }

    private List<AroyaInsight__c> handleInsightsRecomendation(
        Load_Identifier__c log
    ) {
        List<AroyaInsight__c> insightsList = new List<AroyaInsight__c>();
        for (
            InsightsPayload.AdditionalProduct insightAddition : insight.additions
        ) {
            AroyaInsight__c insightRecord = new AroyaInsight__c();
            insightRecord.Insured_Person__c = log.Insured_Person__c;
            insightRecord.Finance_Consult__c = log.Potential__c;
            Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
                JSON.serialize(insightAddition)
            );
            Map<String, String> stringFields = new Map<String, String>{
                'recommendation' => 'main_Text__c'
            };
            setStringFields(insightRecord, payloadMap, stringFields);
            insightsList.add(insightRecord);
        }

        return insightsList;
    }

    private List<AroyaInsight__c> handleInsightsPoliciesRecomendation(
        Load_Identifier__c log
    ) {
        List<AroyaInsight__c> insightsList = new List<AroyaInsight__c>();
        for (
            InsightsPayload.PolicyRecommendation insightPolicy : insight.policies
        ) {
            Life_Policy__c policy = AroyaWrapper.getPolicy(
                insightPolicy.policy_number
            );
            if (policy == null) {
                continue;
            }
            AroyaInsight__c insightRecord = new AroyaInsight__c();
            insightRecord.Life_Policy__c = policy.Id;
            insightRecord.Insured_Person__c = log.Insured_Person__c;
            insightRecord.Finance_Consult__c = log.Potential__c;
            Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
                JSON.serialize(insight)
            );
            Map<String, String> stringFields = new Map<String, String>{
                'recommendation' => 'main_Text__c'
            };
            setStringFields(insightRecord, payloadMap, stringFields);
            insightsList.add(insightRecord);
        }

        return insightsList;
    }

    // Helper method for setting string fields
    private void setStringFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                String value = String.valueOf(payloadMap.get(key));
                if (String.isNotBlank(value)) {
                    record.put(fieldMappings.get(key), value);
                }
            }
        }
    }
}