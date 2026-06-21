public class InsightsPayload {
    public String loadId;
    public List<PolicyRecommendation> policies { get; set; }
    public List<AdditionalProduct> additions { get; set; }

    public class PolicyRecommendation {
        public String policy_number { get; set; }
        public List<String> recommendation { get; set; }
        public Decimal saving { get; set; }
    }

    public class AdditionalProduct {
        public String product_name { get; set; }
        public String recommendation { get; set; }
        public String annualy_fee { get; set; }
    }

    // Static method to deserialize from JSON
    public static InsightsPayload fromJson(String jsonString) {
        return (InsightsPayload) JSON.deserialize(
            jsonString,
            InsightsPayload.class
        );
    }
}