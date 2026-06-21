/**
 * @description Generates sequential IDs for payload consistency
 * Ensures same SF record = same generated ID within a payload
 */
public without sharing class FormsIdGenerator {
    private Integer policyCounter = 0;
    private Integer personCounter = 0;
    private Integer beneficiaryCounter = 0;
    private Map<Id, Integer> sfIdToPersonId = new Map<Id, Integer>();
    private Map<Id, Integer> sfIdToPolicyId = new Map<Id, Integer>();

    /**
     * @description Generate unique policy ID for this payload
     * @return Sequential integer starting from 1
     */
    public Integer nextPolicyId() {
        return ++policyCounter;
    }

    /**
     * @description Generate or retrieve policy ID (ensures same SF Policy = same PolicyId)
     * Used for ParentPolicyId in Change operations
     * @param sfPolicyId Salesforce Policy ID
     * @return Generated policy ID
     */
    public Integer getPolicyId(Id sfPolicyId) {
        if (!sfIdToPolicyId.containsKey(sfPolicyId)) {
            sfIdToPolicyId.put(sfPolicyId, ++policyCounter);
        }
        return sfIdToPolicyId.get(sfPolicyId);
    }

    /**
     * @description Generate or retrieve person ID (ensures same SF Contact = same PersonId)
     * @param sfContactId Salesforce Contact ID
     * @return Generated person ID
     */
    public Integer getPersonId(Id sfContactId) {
        if (!sfIdToPersonId.containsKey(sfContactId)) {
            sfIdToPersonId.put(sfContactId, ++personCounter);
        }
        return sfIdToPersonId.get(sfContactId);
    }

    /**
     * @description Generate unique beneficiary ID
     * @return Sequential integer starting from 1
     */
    public Integer nextBeneficiaryId() {
        return ++beneficiaryCounter;
    }
}