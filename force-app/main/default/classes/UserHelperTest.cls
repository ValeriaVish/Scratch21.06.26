@IsTest
private class UserHelperTest {
    /** Create a basic internal (standard) user using a non-admin profile. */
    private static User makeInternalUser() {
        // Use the current running user's profile — avoids hardcoded English profile
        // names that fail in Hebrew orgs ('Standard User' → 'משתמש סטנדרטי').
        Profile p = [
            SELECT Id
            FROM Profile
            WHERE Id = :UserInfo.getProfileId()
            LIMIT 1
        ];

        String unique = String.valueOf(System.currentTimeMillis());
        User u = new User(
            ProfileId = p.Id,
            UserName = 'test+' + unique + '@example.com',
            Alias = 't' + unique.right(4),
            Email = 'test+' + unique + '@example.com',
            LastName = 'Tester',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;
        return u;
    }

    @IsTest
    static void returnsFalse_forInternalUser() {
        User u = makeInternalUser();
        Test.startTest();
        Boolean isPortal = UserHelper.isPortalUser(u.Id);
        Test.stopTest();
        System.assertEquals(
            false,
            isPortal,
            'Internal/standard users must not be considered portal users.'
        );
    }

    @IsTest
    static void returnsTrue_whenUserNotFound() {
        // Passing null yields no query results -> method should return true per implementation.
        Test.startTest();
        Boolean isPortal = UserHelper.isPortalUser(null);
        Test.stopTest();
        System.assertEquals(
            true,
            isPortal,
            'When the user is not found (null/invalid Id), the method should return true.'
        );
    }
}