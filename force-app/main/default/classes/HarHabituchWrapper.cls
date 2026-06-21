global class HarHabituchWrapper {
    global class HarHabituchPayload {
        public String recordId;
        public String logRecordId;
        public List<PolicyPayload> policies;
    }

    global class PolicyPayload {
        public String POLICY_NUMBER;
        public String MAIN_BRANCH;
        public String PRODUCT_TYPE;
        public String ACTIVE;
        public String TAG;
        public String COMPANY;
        public List<Covers> covers;
    }

    global class Covers {
        public String SECONDARY_BRANCH;
        public String START_DATE;
        public String END_DATE;
        public String PREMIUME_AMOUNT_IN_NIS;
        public String PREMIUME_TYPE;
        public String PLAN_CLASTIFIED;
    }
}