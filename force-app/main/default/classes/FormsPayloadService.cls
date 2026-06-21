/**
 * @description Service for building 2Team Forms API payload from operation snapshots
 */
public with sharing class FormsPayloadService {
    /**
     * @description Build complete payload for 2Team Forms API from Operation snapshots
     * @param operation Operation__c with JSON snapshots populated
     * @return Map<String, Object> Payload ready for API submission
     */
    public Map<String, Object> buildPayload(Operation__c operation) {
        Map<String, Object> payload = new Map<String, Object>();

        // Parse snapshots
        Map<String, Object> newPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            operation.New_Policy_Snapshot_Json__c
        );
        Map<String, Object> client = (Map<String, Object>) JSON.deserializeUntyped(
            operation.Client_Json__c
        );

        // Build policies array
        List<Map<String, Object>> policies = new List<Map<String, Object>>();

        if (String.isNotBlank(operation.Existed_Policy_Snapshot_Json__c)) {
            Map<String, Object> beforePolicy = (Map<String, Object>) JSON.deserializeUntyped(
                operation.Existed_Policy_Snapshot_Json__c
            );

            if (
                operation.Operation_Type__c ==
                FormsEnumMapper.OPERATION_TRANSFER
            ) {
                // TRANSFER: 3-policy assembly
                // Read agent-chosen status from form JSON and remove it (not part of API payload)
                Integer transferStatusId = resolveTransferPolicyStatusId(
                    operation.New_Policy_Form_Json__c
                );

                Integer beforeId = (Integer) beforePolicy.get('PolicyId');
                Integer newId = (Integer) newPolicy.get('PolicyId');
                Integer afterId = Math.max(beforeId, newId) + 1;

                Map<String, Object> afterPolicy = buildTransferAfterPolicy(
                    beforePolicy,
                    afterId,
                    newId,
                    transferStatusId
                );

                // Policy 1 (before): ParentPolicyId points to the "after" version of itself
                beforePolicy.put('ParentPolicyId', afterId);
                // Policy 3 (new): ReplacedPolicies lists the "after" (cancelled/cleared) old policy
                newPolicy.put('ReplacedPolicies', new List<Integer>{ afterId });

                // Cleared: accumulation stays in old policy, new policy starts fresh
                if (transferStatusId == FormsEnumMapper.POLICY_STATUS_CLEARED) {
                    newPolicy.put('BalanceForPension', 0.0);
                    newPolicy.put('BalanceForCapital', 0.0);
                }

                policies.add(beforePolicy); // Policy 1: before transfer
                policies.add(afterPolicy); // Policy 2: after transfer (cancelled/cleared)
                policies.add(newPolicy); // Policy 3: new destination policy
            } else {
                // CHANGE: 2-policy assembly — before (existed) + new
                policies.add(beforePolicy);
                policies.add(newPolicy);
            }
        } else {
            policies.add(newPolicy);
        }

        payload.put('policies', policies);
        payload.put('client', client);

        return payload;
    }

    /**
     * @description Read the agent-chosen transfer policy status from New_Policy_Form_Json__c.
     * Defaults to CANCELLED (11) if not set — covers ~90% of transfer cases.
     */
    private Integer resolveTransferPolicyStatusId(String newPolicyFormJson) {
        if (String.isBlank(newPolicyFormJson)) {
            return FormsEnumMapper.POLICY_STATUS_CANCELED;
        }
        Map<String, Object> formJson = (Map<String, Object>) JSON.deserializeUntyped(
            newPolicyFormJson
        );
        String statusStr = FormsEnumMapper.toStringOrDefault(
            formJson.get('_transferPolicyStatusId'),
            null
        );
        if (
            statusStr == String.valueOf(FormsEnumMapper.POLICY_STATUS_CLEARED)
        ) {
            return FormsEnumMapper.POLICY_STATUS_CLEARED; // 3
        }
        return FormsEnumMapper.POLICY_STATUS_CANCELED; // 11 (default)
    }

    /**
     * @description Derive the "after transfer" old policy from the "before" snapshot.
     * Clones the before policy, assigns a new ID, sets status/linkage arrays, and
     * zeros out financial fields that no longer apply once the policy is transferred.
     *
     * Fields to zero (TBD — placeholder list derived from 2Team example):
     * InsuredSalary, MonthlyDeposit, DisabilityAmount,
     * PensionAllowanceRelatives, PensionAllowanceSpouse, PensionAllowanceChildren,
     * PredictedAllowance.
     * For Cancelled (11): BalanceForPension is also zeroed (funds transferred out).
     * For Cleared (3): BalanceForPension is kept (funds stay in old policy).
     */
    private Map<String, Object> buildTransferAfterPolicy(
        Map<String, Object> beforePolicy,
        Integer afterId,
        Integer newPolicyId,
        Integer statusId
    ) {
        Map<String, Object> after = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(beforePolicy)
        );

        after.put('PolicyId', afterId);
        after.put('ParentPolicyId', 0);
        after.put('PolicyStatusId', statusId);
        after.put('PoliciesExchanged', new List<Integer>{ newPolicyId });
        after.put('ReplacedPolicies', new List<Integer>());

        // Fields always zeroed after transfer (deposits and obligations move to new policy)
        after.put('InsuredSalary', 0.0);
        after.put('MonthlyDeposit', 0.0);
        after.put('DisabilityAmount', 0.0);
        after.put('PensionAllowanceRelatives', 0.0);
        after.put('PensionAllowanceSpouse', 0.0);
        after.put('PensionAllowanceChildren', 0.0);
        after.put('PredictedAllowance', 0.0);

        // For full cancellation: accumulation also moves to new policy
        if (statusId == FormsEnumMapper.POLICY_STATUS_CANCELED) {
            after.put('BalanceForPension', 0.0);
            after.put('BalanceForCapital', 0.0);
        }
        // For clearing (Cleared/Msulelket): accumulation stays — keep BalanceForPension as-is

        return after;
    }
}