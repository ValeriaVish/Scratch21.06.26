/**
 * @description Service for building policy/client snapshots from SF data and calculator results
 */
public with sharing class FormsSnapshotService {
    public class SnapshotResult {
        public String newPolicySnapshotJson;
        public String existedPolicySnapshotJson;
        public String clientJson;
        public String transferPolicyStatusId;
    }

    /**
     * @description Build snapshots for operation
     * @param policyId Salesforce Policy ID (can be null for New operations)
     * @param contactId Salesforce Contact ID
     * @param operationType Operation type code ('5' = New, '3' = Change)
     * @param policyType 'Pension' or 'Risk'
     * @param newPolicyForm The new/after-change policy form data from pratCalculator
     * @param calculatorResults calculatedPolicy from pratCalculator
     * @param existedPolicyForm The existed/before-change policy form data (null for New operations)
     * @return SnapshotResult with JSON strings for new policy, current policy (if Change), and client
     */
    public SnapshotResult buildSnapshots(
        Id policyId,
        Id contactId,
        String operationType,
        String policyType,
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        Map<String, Object> existedPolicyForm
    ) {
        IFormsSnapshotBuilder builder = FormsSnapshotBuilderFactory.getBuilder(
            policyType
        );
        FormsBaseSnapshotBuilder baseBuilder = (FormsBaseSnapshotBuilder) builder;
        // Provide contactId so buildNewPolicySnapshot can query Employment_Status__c for NEW ops
        baseBuilder.contactId = contactId;
        baseBuilder.existedPolicyForm = existedPolicyForm;

        // Extract internal LWC metadata from newPolicyForm and set on builder.
        // Strip before snapshot building so it never leaks into the serialized payload.
        String detectedChangeType = FormsEnumMapper.toStringOrDefault(
            newPolicyForm.get('_detectedChangeType'),
            null
        );
        baseBuilder.detectedChangeType = detectedChangeType;
        newPolicyForm.remove('_detectedChangeType');

        // Strip transfer-specific metadata; stored on builder for payload assembly later.
        String transferPolicyStatusId = FormsEnumMapper.toStringOrDefault(
            newPolicyForm.get('_transferPolicyStatusId'),
            null
        );
        baseBuilder.transferPolicyStatusId = transferPolicyStatusId;
        newPolicyForm.remove('_transferPolicyStatusId');
        SnapshotResult result = new SnapshotResult();

        // Resolve carrier for resolveProducerId() so the new policy snapshot can set ProducerId.
        // Two paths are tried in order; the first that finds a carrier wins.
        //
        // Path 1 — VAT lookup (Pension): pensionCalculatorForm sets formData.VAT from
        // PENSION_FUND_DATA[kerenNo].vat, which is the carrier's Vat_Number__c value.
        // This path also handles fund migration where the carrier changes.
        String vat = FormsEnumMapper.toStringOrDefault(
            newPolicyForm.get('VAT'),
            null
        );
        if (String.isNotBlank(vat)) {
            List<Account> carriers = [
                SELECT ProducerID_2TEAM__c
                FROM Account
                WHERE Vat_Number__c = :vat AND ProducerID_2TEAM__c != NULL
                LIMIT 1
            ];
            if (!carriers.isEmpty()) {
                baseBuilder.resolvedCarrier = carriers[0];
            }
        }

        // Path 2 — Account ID lookup (Risk): riskCalculatorForm stores the carrier
        // Salesforce Account ID in formData.ProducerID (used for combobox binding).
        // VAT is not populated for Risk policies, so this fallback handles that case.
        if (baseBuilder.resolvedCarrier == null) {
            String producerId = FormsEnumMapper.toStringOrDefault(
                newPolicyForm.get('ProducerID'),
                null
            );
            if (String.isNotBlank(producerId)) {
                try {
                    Id accountId = Id.valueOf(producerId);
                    List<Account> carriersByAccountId = [
                        SELECT ProducerID_2TEAM__c
                        FROM Account
                        WHERE Id = :accountId AND ProducerID_2TEAM__c != NULL
                        LIMIT 1
                    ];
                    if (!carriersByAccountId.isEmpty()) {
                        baseBuilder.resolvedCarrier = carriersByAccountId[0];
                    }
                } catch (StringException e) {
                    // ProducerID is not a valid Salesforce ID (e.g. a numeric 2Team ID) — skip
                }
            }
        }

        // For CHANGE and TRANSFER operations, build existed policy snapshot first.
        // This sets builder.existingPolicy for system fields (PolicyPresetId, AgentNumber, FundStatus).
        // Serialization is deferred until after the new policy is built so we can set
        // ParentPolicyId on the existing policy to point to the new replacement policy.
        Map<String, Object> currentPolicyMap = null;
        if (
            operationType == FormsEnumMapper.OPERATION_CHANGE ||
            operationType == FormsEnumMapper.OPERATION_TRANSFER
        ) {
            currentPolicyMap = builder.buildCurrentPolicySnapshot(policyId);
        }

        // Build new policy from calculator data
        Map<String, Object> newPolicyMap = builder.buildNewPolicySnapshot(
            newPolicyForm,
            calculatorResults,
            operationType,
            null
        );

        // For CHANGE: existing policy points to new replacement policy via ParentPolicyId.
        // This is the 2Team convention: "here is the policy ID that is replacing me."
        if (currentPolicyMap != null) {
            Integer newPolicyId = (Integer) newPolicyMap.get('PolicyId');
            currentPolicyMap.put('ParentPolicyId', newPolicyId);
            result.existedPolicySnapshotJson = JSON.serialize(currentPolicyMap);
        }

        // Build client snapshot (includes Contact, Employer, Family, etc.)
        Map<String, Object> clientMap = builder.buildClientSnapshot(
            contactId,
            newPolicyForm
        );

        newPolicyMap.put('PersonId', 0);

        // Serialize snapshots
        result.newPolicySnapshotJson = JSON.serialize(newPolicyMap);
        result.clientJson = JSON.serialize(clientMap);
        result.transferPolicyStatusId = baseBuilder.transferPolicyStatusId;

        return result;
    }
}