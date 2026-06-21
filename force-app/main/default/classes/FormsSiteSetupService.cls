public with sharing class FormsSiteSetupService {
    public static final String SITE_NAME = 'FormsIntegration';
    public static final String PERMISSION_SET_NAME = 'Forms_Integration_Guest_Access';

    /**
     * Ensures the Forms Integration Site Guest User has the permission set that grants
     * access to the FormsIntegrationApi Apex REST endpoint. Safe to call repeatedly —
     * if the assignment already exists, it's reported as success without a re-insert.
     */
    public static Map<String, Object> assignGuestPermissionSet() {
        Map<String, Object> result = new Map<String, Object>();

        List<Site> sites = [
            SELECT Id, Name, GuestUserId
            FROM Site
            WHERE Name = :SITE_NAME
            LIMIT 1
        ];
        if (sites.isEmpty()) {
            result.put('success', false);
            result.put(
                'error',
                'לא נמצא Site בשם "' + SITE_NAME + '". ודא שה-Site נפרס לארגון.'
            );
            return result;
        }
        Id guestUserId = sites[0].GuestUserId;
        if (guestUserId == null) {
            result.put('success', false);
            result.put('error', 'ל-Site אין Guest User משויך.');
            return result;
        }

        List<PermissionSet> psList = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = :PERMISSION_SET_NAME
            LIMIT 1
        ];
        if (psList.isEmpty()) {
            result.put('success', false);
            result.put(
                'error',
                'PermissionSet "' +
                    PERMISSION_SET_NAME +
                    '" לא קיים. ודא שהוא נפרס.'
            );
            return result;
        }

        List<PermissionSetAssignment> existing = [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE AssigneeId = :guestUserId AND PermissionSetId = :psList[0].Id
            LIMIT 1
        ];
        if (!existing.isEmpty()) {
            result.put('success', true);
            result.put('message', 'ההרשאה כבר הייתה משויכת');
            result.put('guestUserId', guestUserId);
            return result;
        }

        try {
            insert new PermissionSetAssignment(
                AssigneeId = guestUserId,
                PermissionSetId = psList[0].Id
            );
            result.put('success', true);
            result.put('message', 'ההרשאה שויכה ל-Guest User בהצלחה');
            result.put('guestUserId', guestUserId);
        } catch (Exception e) {
            result.put('success', false);
            result.put('error', 'שגיאה בשיוך ההרשאה: ' + e.getMessage());
        }
        return result;
    }
}