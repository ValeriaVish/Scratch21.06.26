/**
 * @description Interface for policy-specific snapshot builders
 */
public interface IFormsSnapshotBuilder {
    /**
     * @description Build new policy snapshot from form data
     * @param newPolicyForm The new/after-change policy form data from pratCalculator
     * @param calculatorResults calculatedPolicy from pratCalculator
     * @param operationType Operation type code
     * @param parentPolicyId Generated ID of parent policy (for Change operations)
     * @return Map representing new policy object
     */
    Map<String, Object> buildNewPolicySnapshot(
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        String operationType,
        Integer parentPolicyId
    );

    /**
     * @description Build current policy snapshot from Salesforce data
     * @param policyId Salesforce Policy ID
     * @return Map representing current policy object
     */
    Map<String, Object> buildCurrentPolicySnapshot(Id policyId);

    /**
     * @description Build client snapshot from Salesforce data
     * @param contactId Salesforce Contact ID
     * @param newPolicyForm The new/after-change policy form data for salary fields
     * @return Map representing client object
     */
    Map<String, Object> buildClientSnapshot(
        Id contactId,
        Map<String, Object> newPolicyForm
    );
}