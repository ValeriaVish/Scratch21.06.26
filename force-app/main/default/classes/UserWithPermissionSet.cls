@isTest
public class UserWithPermissionSet {
    public static void createUserWithAssignedPermissionSet() {
        String uniqueUserName =
            'standarduser' +
            DateTime.now().getTime() +
            '@testorg.com';

        // MINIMAL FIX: don't assume the profile name exists
        List<Profile> ps = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Productive Finance'
            LIMIT 1
        ];
        Id profileId = (!ps.isEmpty()) ? ps[0].Id : UserInfo.getProfileId(); // fallback

        User u = new User(
            Alias = 'standt',
            Email = 'standarduser@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Testing',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profileId,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = uniqueUserName
        );
        insert u;
        System.debug('Created user profileId=' + u.ProfileId);
        System.debug(
            'Perm sets count=' +
            [
                SELECT COUNT()
                FROM PermissionSet
                WHERE
                    Name IN (
                        'Productive_Finance',
                        'Productive_Server_Callout',
                        'Insurance_Companies',
                        'Mortgage_Processes'
                    )
            ]
        );

        PermissionSet productiveFinancePS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Productive_Finance'
        ];
        PermissionSetAssignment permissionSetAssignment1 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = productiveFinancePS.Id
        );
        insert permissionSetAssignment1;

        PermissionSet productiveServerCalloutPS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Productive_Server_Callout'
        ];
        PermissionSetAssignment permissionSetAssignment2 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = productiveServerCalloutPS.Id
        );
        insert permissionSetAssignment2;

        PermissionSet insuranceCompaniesPS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Insurance_Companies'
        ];
        PermissionSetAssignment permissionSetAssignment3 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = insuranceCompaniesPS.Id
        );
        insert permissionSetAssignment3;

        PermissionSet mortgageProcessesPS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Mortgage_Processes'
        ];
        PermissionSetAssignment permissionSetAssignment4 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = mortgageProcessesPS.Id
        );
        insert permissionSetAssignment4;
    }

    public static void createSystemAdministartorWithAssignedPermissionSet() {
        String uniqueUserName =
            'standarduser' +
            DateTime.now().getTime() +
            '@testorg.com';

        List<Profile> ps = [
            SELECT Id
            FROM Profile
            WHERE Name = 'System Administrator'
            LIMIT 1
        ];
        Id profileId = (!ps.isEmpty()) ? ps[0].Id : UserInfo.getProfileId(); // fallback

        User u = new User(
            Alias = 'standt',
            Email = 'standarduser@testorg.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Testing',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profileId,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = uniqueUserName
        );
        insert u;
        PermissionSet productiveFinancePS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Productive_Finance'
        ];
        PermissionSetAssignment permissionSetAssignment1 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = productiveFinancePS.Id
        );
        insert permissionSetAssignment1;

        PermissionSet productiveServerCalloutPS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Productive_Server_Callout'
        ];
        PermissionSetAssignment permissionSetAssignment2 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = productiveServerCalloutPS.Id
        );
        insert permissionSetAssignment2;

        PermissionSet insuranceCompaniesPS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Insurance_Companies'
        ];
        PermissionSetAssignment permissionSetAssignment3 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = insuranceCompaniesPS.Id
        );
        insert permissionSetAssignment3;

        PermissionSet mortgageProcessesPS = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Mortgage_Processes'
        ];
        PermissionSetAssignment permissionSetAssignment4 = new PermissionSetAssignment(
            AssigneeId = u.Id,
            PermissionSetId = mortgageProcessesPS.Id
        );
        insert permissionSetAssignment4;
    }
}