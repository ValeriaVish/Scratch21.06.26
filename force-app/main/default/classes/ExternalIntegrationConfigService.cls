public with sharing class ExternalIntegrationConfigService {
    public class MislakaConfig {
        public String city;
        public String street;
        public String houseNumber;
        public String zipCode;
        public String phone;
        public Boolean useVat;
    }

    public class WhatsAppConfig {
        public String instanceId;
    }

    @TestVisible
    static List<Global_External_Service_Data__mdt> testConfigsOverride;

    // ------------------ PUBLIC API ------------------ //

    public static MislakaConfig getMislakaConfigForCurrentUser() {
        return getMislakaConfig(UserInfo.getUserId());
    }

    public static MislakaConfig getMislakaConfig(Id userId) {
        Global_External_Service_Data__mdt mdt = resolveConfig(
            'MISLAKA',
            userId
        );
        if (mdt == null) {
            return null;
        }
        MislakaConfig cfg = new MislakaConfig();
        cfg.city = mdt.Mislaka_City__c;
        cfg.street = mdt.Mislaka_Street__c;
        cfg.houseNumber = mdt.Mislaka_House_Number__c;
        cfg.zipCode = mdt.Mislaka_Zip_Code__c;
        cfg.phone = mdt.Mislaka_Phone__c;
        cfg.useVat = mdt.Mislaka_Use_Vat__c;
        return cfg;
    }

    public static WhatsAppConfig getWhatsAppConfigForCurrentUser() {
        Global_External_Service_Data__mdt mdt = resolveConfig(
            'WHATSAPP',
            UserInfo.getUserId()
        );
        if (mdt == null) {
            return null;
        }
        WhatsAppConfig cfg = new WhatsAppConfig();
        cfg.instanceId = mdt.WhatsApp_Instance_Id__c;
        return cfg;
    }

    // ------------------ INTERNAL RESOLUTION LOGIC ------------------ //

    // <--- NEW helper: this is where we switch to testConfigsOverride in tests
    private static List<Global_External_Service_Data__mdt> getConfigs(
        String integrationKey
    ) {
        if (Test.isRunningTest() && testConfigsOverride != null) {
            List<Global_External_Service_Data__mdt> filtered = new List<Global_External_Service_Data__mdt>();
            for (Global_External_Service_Data__mdt c : testConfigsOverride) {
                if (c.Integration_Key__c == integrationKey && c.Active__c) {
                    filtered.add(c);
                }
            }
            return filtered;
        }

        // normal runtime – real CMDT query
        return [
            SELECT
                Integration_Key__c,
                Target_Level__c,
                Target_Value__c,
                Is_Default__c,
                Active__c,
                Mislaka_City__c,
                Mislaka_Street__c,
                Mislaka_House_Number__c,
                Mislaka_Zip_Code__c,
                Mislaka_Phone__c,
                Mislaka_Use_Vat__c,
                WhatsApp_Instance_Id__c
            FROM Global_External_Service_Data__mdt
            WHERE Integration_Key__c = :integrationKey AND Active__c = TRUE
        ];
    }

    private static Global_External_Service_Data__mdt resolveConfig(
        String integrationKey,
        Id userId
    ) {
        User u = [
            SELECT Id, ProfileId, UserRoleId
            FROM User
            WHERE Id = :userId
            LIMIT 1
        ];

        // Get groups
        Set<Id> groupIds = new Set<Id>();
        for (GroupMember gm : [
            SELECT GroupId
            FROM GroupMember
            WHERE UserOrGroupId = :userId
        ]) {
            groupIds.add(gm.GroupId);
        }

        // <--- use getConfigs() instead of inline SOQL
        List<Global_External_Service_Data__mdt> configs = getConfigs(
            integrationKey
        );

        // Priority: User > Group > Role > Profile > Org default

        // User
        for (Global_External_Service_Data__mdt c : configs) {
            if (
                c.Target_Level__c == 'User' &&
                c.Target_Value__c == String.valueOf(u.Id)
            ) {
                return c;
            }
        }

        // Group
        if (!groupIds.isEmpty()) {
            for (Global_External_Service_Data__mdt c : configs) {
                if (
                    c.Target_Level__c == 'PublicGroup' &&
                    groupIds.contains((Id) c.Target_Value__c)
                ) {
                    return c;
                }
            }
        }

        // Role
        if (u.UserRoleId != null) {
            for (Global_External_Service_Data__mdt c : configs) {
                if (
                    c.Target_Level__c == 'Role' &&
                    c.Target_Value__c == String.valueOf(u.UserRoleId)
                ) {
                    return c;
                }
            }
        }

        // Profile
        for (Global_External_Service_Data__mdt c : configs) {
            if (
                c.Target_Level__c == 'Profile' &&
                c.Target_Value__c == String.valueOf(u.ProfileId)
            ) {
                return c;
            }
        }

        // Org default
        for (Global_External_Service_Data__mdt c : configs) {
            if (c.Target_Level__c == 'Org' && c.Is_Default__c) {
                return c;
            }
        }

        return null;
    }
}