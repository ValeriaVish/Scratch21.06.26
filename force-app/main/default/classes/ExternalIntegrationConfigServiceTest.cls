@IsTest
private class ExternalIntegrationConfigServiceTest {
    @testSetup
    static void setupTestData() {
        // Your helper that creates the standard test user with permission set
        UserWithPermissionSet.createSystemAdministartorWithAssignedPermissionSet();
    }

    private static User getStandardUser() {
        return [
            SELECT Id, UserName, ProfileId, UserRoleId
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
    }

    // -------- Helpers to build in-memory CMDT records -------- //

    private static Global_External_Service_Data__mdt makeMislaka(
        String targetLevel,
        String targetValue,
        Boolean isDefault
    ) {
        Global_External_Service_Data__mdt c = new Global_External_Service_Data__mdt();
        c.Integration_Key__c = 'MISLAKA';
        c.Target_Level__c = targetLevel;
        c.Target_Value__c = targetValue;
        c.Is_Default__c = isDefault;
        c.Active__c = true;
        c.Mislaka_City__c = 'תל אביב';
        c.Mislaka_Street__c = 'דיזינגוף';
        c.Mislaka_House_Number__c = '10';
        c.Mislaka_Zip_Code__c = '12345';
        c.Mislaka_Phone__c = '0501234567';
        c.Mislaka_Use_Vat__c = true;
        return c;
    }

    private static Global_External_Service_Data__mdt makeWhatsapp(
        String targetLevel,
        String targetValue
    ) {
        Global_External_Service_Data__mdt c = new Global_External_Service_Data__mdt();
        c.Integration_Key__c = 'WHATSAPP';
        c.Target_Level__c = targetLevel;
        c.Target_Value__c = targetValue;
        c.Active__c = true;
        c.Is_Default__c = false;
        c.WhatsApp_Instance_Id__c = 'INSTANCE-123';
        return c;
    }

    // ------------- TESTS ------------- //

    @IsTest
    static void testUserLevelMislakaConfig() {
        User u = getStandardUser();

        // User-level + Org default (user should win)
        ExternalIntegrationConfigService.testConfigsOverride = new List<Global_External_Service_Data__mdt>{
            makeMislaka('User', String.valueOf(u.Id), false),
            makeMislaka('Org', null, true)
        };

        System.runAs(u) {
            ExternalIntegrationConfigService.MislakaConfig cfg = ExternalIntegrationConfigService.getMislakaConfigForCurrentUser();

            System.assertNotEquals(
                null,
                cfg,
                'Config should not be null for user-level match'
            );
            System.assertEquals('תל אביב', cfg.city);
            System.assertEquals(true, cfg.useVat);
        }
    }

    @IsTest
    static void testGroupLevelWhatsappConfig() {
        User u = getStandardUser();

        // Create a group and add the standard user
        Group g = new Group(Name = 'Test Group', Type = 'Regular');
        insert g;
        insert new GroupMember(GroupId = g.Id, UserOrGroupId = u.Id);

        ExternalIntegrationConfigService.testConfigsOverride = new List<Global_External_Service_Data__mdt>{
            makeWhatsapp('PublicGroup', String.valueOf(g.Id))
        };

        System.runAs(u) {
            ExternalIntegrationConfigService.WhatsAppConfig cfg = ExternalIntegrationConfigService.getWhatsAppConfigForCurrentUser();

            System.assertNotEquals(
                null,
                cfg,
                'Config should not be null for group-level WHATSAPP'
            );
            System.assertEquals('INSTANCE-123', cfg.instanceId);
        }
    }

    @IsTest
    static void testRoleLevelMislakaConfig() {
        User u = getStandardUser();

        // Give the user a role
        UserRole r = new UserRole(Name = 'Test Role');
        insert r;
        u.UserRoleId = r.Id;
        update u;

        ExternalIntegrationConfigService.testConfigsOverride = new List<Global_External_Service_Data__mdt>{
            makeMislaka('Role', String.valueOf(r.Id), false)
        };

        System.runAs(u) {
            ExternalIntegrationConfigService.MislakaConfig cfg = ExternalIntegrationConfigService.getMislakaConfigForCurrentUser();

            System.assertNotEquals(
                null,
                cfg,
                'Config should not be null for role-level match'
            );
            System.assertEquals('תל אביב', cfg.city);
        }
    }

    @IsTest
    static void testProfileLevelMislakaConfig() {
        User u = getStandardUser();

        ExternalIntegrationConfigService.testConfigsOverride = new List<Global_External_Service_Data__mdt>{
            makeMislaka('Profile', String.valueOf(u.ProfileId), false)
        };

        System.runAs(u) {
            ExternalIntegrationConfigService.MislakaConfig cfg = ExternalIntegrationConfigService.getMislakaConfigForCurrentUser();

            System.assertNotEquals(
                null,
                cfg,
                'Config should not be null for profile-level match'
            );
            System.assertEquals('תל אביב', cfg.city);
        }
    }

    @IsTest
    static void testOrgDefaultMislakaConfig() {
        User u = getStandardUser();

        ExternalIntegrationConfigService.testConfigsOverride = new List<Global_External_Service_Data__mdt>{
            makeMislaka('Org', null, true)
        };

        System.runAs(u) {
            ExternalIntegrationConfigService.MislakaConfig cfg = ExternalIntegrationConfigService.getMislakaConfigForCurrentUser();

            System.assertNotEquals(
                null,
                cfg,
                'Config should not be null for org default'
            );
            System.assertEquals('תל אביב', cfg.city);
        }
    }

    @IsTest
    static void testNoConfigReturnsNull() {
        User u = getStandardUser();

        // No configs at all
        ExternalIntegrationConfigService.testConfigsOverride = new List<Global_External_Service_Data__mdt>();

        System.runAs(u) {
            ExternalIntegrationConfigService.MislakaConfig misCfg = ExternalIntegrationConfigService.getMislakaConfigForCurrentUser();
            ExternalIntegrationConfigService.WhatsAppConfig waCfg = ExternalIntegrationConfigService.getWhatsAppConfigForCurrentUser();

            System.assertEquals(
                null,
                misCfg,
                'Mislaka config should be null when no CMDT matches'
            );
            System.assertEquals(
                null,
                waCfg,
                'WhatsApp config should be null when no CMDT matches'
            );
        }
    }
}