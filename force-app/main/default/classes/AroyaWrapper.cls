public class AroyaWrapper {
    public class BalancePayload {
        public String loadId;
        public String Zikna;
        public String Alman;
        public String Yeled;
        public String Haim;
        public String Mashkanta;
        public String Kosher;
        public String Pensya;
        public String Bituach;
        public String Gemel;
        public String Hishtalmut;
        public String Prat;
        public String Total;
    }

    public class InsightPayload {
        public String recordId;
        public List<Policy> policies;
        public List<Addition> additions;
    }

    public class Policy {
        public String policy_number;
        public List<String> recommendation;
        public Decimal saving;
    }

    public class Addition {
        public String product_name;
        public String recommendation;
        public Decimal annualy_fee;
    }

    public static Life_Policy__c getPolicy(String policyNumber) {
        String searchValue = policyNumber != null ? policyNumber : '/';
        List<Life_Policy__c> policies = [
            SELECT
                Id,
                Name,
                Policy_Number__c,
                Insured_Person__c,
                Potential__c,
                Carrier__c
            FROM Life_Policy__c
            WHERE Policy_Number__c = :searchValue
            LIMIT 1
        ];
        if (policies.isEmpty()) {
            return null;
        }
        return policies[0];
    }

    public static Load_Identifier__c getLog(String logId) {
        String searchValue = logId != null ? logId : '/';
        List<Load_Identifier__c> logs = [
            SELECT Id, Name, Insured_Person__c, Potential__c
            FROM Load_Identifier__c
            WHERE Id = :searchValue
            LIMIT 1
        ];
        if (logs.isEmpty()) {
            return null;
        }
        return logs[0];
    }
}