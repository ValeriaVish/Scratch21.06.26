@IsTest
private class PermissionSetServiceTest {
    private static final String NON_EXISTENT_PS =
        'NonExistentPermissionSet_XYZ_' + System.currentTimeMillis();

    private static String resolveInsuranceCompaniesPsName() {
        List<String> candidates = new List<String>{
            'Insurance_Companies',
            'ProFin__Insurance_Companies'
        };
        List<PermissionSet> psList = [
            SELECT Name
            FROM PermissionSet
            WHERE Name IN :candidates
            LIMIT 1
        ];
        return psList.isEmpty() ? null : psList[0].Name;
    }

    @TestSetup
    static void setup() {
        String psName = resolveInsuranceCompaniesPsName();
        if (String.isBlank(psName)) {
            return;
        }
        List<PermissionSet> psList = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = :psName
            LIMIT 1
        ];
        List<Profile> profiles = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Standard User'
            LIMIT 1
        ];
        if (profiles.isEmpty()) {
            profiles = [
                SELECT Id
                FROM Profile
                WHERE Name != 'System Administrator'
                LIMIT 1
            ];
        }
        Id profileId = !profiles.isEmpty()
            ? profiles[0].Id
            : UserInfo.getProfileId();
        String unique = 'psst' + System.currentTimeMillis() + '@testorg.com';
        User u = new User(
            Alias = 'psst',
            Email = unique,
            EmailEncodingKey = 'UTF-8',
            LastName = 'PSSTest',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profileId,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = unique
        );
        insert u;
        insert new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = psList[0].Id
        );
    }

    @IsTest
    static void returnsFalse_whenPermissionSetDoesNotExist() {
        Test.startTest();
        Boolean result = PermissionSetService.currentUserHasPermissionSet(
            NON_EXISTENT_PS
        );
        Test.stopTest();
        System.assertEquals(
            false,
            result,
            'Non-existent permission set must return false'
        );
    }

    @IsTest
    static void returnsTrue_whenUserHasDirectAssignment() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE Alias = 'psst' AND LastName = 'PSSTest'
            LIMIT 1
        ];
        System.assert(
            !users.isEmpty(),
            'Setup failed: Insurance_Companies PS not found in org'
        );
        Boolean result;
        Test.startTest();
        System.runAs(users[0]) {
            result = PermissionSetService.currentUserHasPermissionSet(
                resolveInsuranceCompaniesPsName()
            );
        }
        Test.stopTest();
        System.assertEquals(
            true,
            result,
            'User with direct assignment must return true'
        );
    }

    @IsTest
    static void returnsFalse_whenUserLacksPermissionSet() {
        User u = createUserWithoutInsuranceCompanies();
        Boolean result;
        Test.startTest();
        System.runAs(u) {
            result = PermissionSetService.currentUserHasPermissionSet(
                resolveInsuranceCompaniesPsName()
            );
        }
        Test.stopTest();
        System.assertEquals(
            false,
            result,
            'User without assignment must return false'
        );
    }

    @IsTest
    static void invocable_returnsEmptyList_whenEmptyRequest() {
        Test.startTest();
        List<PermissionSetService.HasPermissionSetResponse> responses = PermissionSetService.hasPermissionSet(
            new List<PermissionSetService.HasPermissionSetRequest>()
        );
        Test.stopTest();
        System.assertEquals(0, responses.size());
    }

    @IsTest
    static void invocable_returnsResult_perRequest() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE Alias = 'psst' AND LastName = 'PSSTest'
            LIMIT 1
        ];
        System.assert(
            !users.isEmpty(),
            'Setup failed: Insurance_Companies PS not found in org'
        );
        PermissionSetService.HasPermissionSetRequest req = new PermissionSetService.HasPermissionSetRequest();
        req.permissionSetName = resolveInsuranceCompaniesPsName();

        List<PermissionSetService.HasPermissionSetResponse> responses;
        Test.startTest();
        System.runAs(users[0]) {
            responses = PermissionSetService.hasPermissionSet(
                new List<PermissionSetService.HasPermissionSetRequest>{ req }
            );
        }
        Test.stopTest();

        System.assertEquals(1, responses.size());
        System.assertEquals(true, responses[0].hasPermission);
    }

    @IsTest
    static void invocable_handlesMultipleRequests() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE Alias = 'psst' AND LastName = 'PSSTest'
            LIMIT 1
        ];
        System.assert(
            !users.isEmpty(),
            'Setup failed: Insurance_Companies PS not found in org'
        );
        PermissionSetService.HasPermissionSetRequest req1 = new PermissionSetService.HasPermissionSetRequest();
        req1.permissionSetName = resolveInsuranceCompaniesPsName();
        PermissionSetService.HasPermissionSetRequest req2 = new PermissionSetService.HasPermissionSetRequest();
        req2.permissionSetName = NON_EXISTENT_PS;

        List<PermissionSetService.HasPermissionSetResponse> responses;
        Test.startTest();
        System.runAs(users[0]) {
            responses = PermissionSetService.hasPermissionSet(
                new List<PermissionSetService.HasPermissionSetRequest>{
                    req1,
                    req2
                }
            );
        }
        Test.stopTest();

        System.assertEquals(2, responses.size());
        System.assertEquals(
            true,
            responses[0].hasPermission,
            'First request: existing PS with assignment'
        );
        System.assertEquals(
            false,
            responses[1].hasPermission,
            'Second request: non-existent PS'
        );
    }

    private static User createUserWithoutInsuranceCompanies() {
        List<Profile> ps = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Standard User'
            LIMIT 1
        ];
        if (ps.isEmpty()) {
            ps = [
                SELECT Id
                FROM Profile
                WHERE Name != 'System Administrator'
                LIMIT 1
            ];
        }
        Id profileId = !ps.isEmpty() ? ps[0].Id : UserInfo.getProfileId();

        String unique = 'psg' + System.currentTimeMillis() + '@testorg.com';
        User u = new User(
            Alias = 'psg',
            Email = unique,
            EmailEncodingKey = 'UTF-8',
            LastName = 'NoPS',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profileId,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = unique
        );
        insert u;
        return u;
    }
}