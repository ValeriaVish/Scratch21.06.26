public with sharing class PermissionSetService {
    public class HasPermissionSetRequest {
        @InvocableVariable(required=true)
        public String permissionSetName;
    }

    public class HasPermissionSetResponse {
        @InvocableVariable
        public Boolean hasPermission;
    }

    @InvocableMethod(
        label='Has Permission Set'
        description='Returns true if the current user has the given permission set, whether assigned directly or via a Permission Set Group'
    )
    public static List<HasPermissionSetResponse> hasPermissionSet(
        List<HasPermissionSetRequest> requests
    ) {
        List<HasPermissionSetResponse> responses = new List<HasPermissionSetResponse>();
        for (HasPermissionSetRequest req : requests) {
            HasPermissionSetResponse res = new HasPermissionSetResponse();
            res.hasPermission = currentUserHasPermissionSet(
                req.permissionSetName
            );
            responses.add(res);
        }
        return responses;
    }

    public static Boolean currentUserHasPermissionSet(
        String permissionSetName
    ) {
        List<PermissionSet> ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = :permissionSetName
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (ps.isEmpty()) {
            return false;
        }
        Id psId = ps[0].Id;
        Id userId = UserInfo.getUserId();

        // Direct assignment
        List<PermissionSetAssignment> direct = [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE PermissionSetId = :psId AND AssigneeId = :userId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (!direct.isEmpty()) {
            return true;
        }

        // Via Permission Set Group
        List<PermissionSetGroupComponent> groupComponents = [
            SELECT PermissionSetGroupId
            FROM PermissionSetGroupComponent
            WHERE PermissionSetId = :psId
            WITH SYSTEM_MODE
        ];
        if (groupComponents.isEmpty()) {
            return false;
        }
        Set<Id> groupIds = new Set<Id>();
        for (PermissionSetGroupComponent c : groupComponents) {
            groupIds.add(c.PermissionSetGroupId);
        }
        List<PermissionSetAssignment> viaGroup = [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE
                PermissionSet.PermissionSetGroupId IN :groupIds
                AND AssigneeId = :userId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        return !viaGroup.isEmpty();
    }
}