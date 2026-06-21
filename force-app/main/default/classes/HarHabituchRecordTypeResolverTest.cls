@IsTest
private class HarHabituchRecordTypeResolverTest {
    // Helper to create a mock Covers record
    private static HarHabituchWrapper.Covers makeCover(String branch) {
        HarHabituchWrapper.Covers c = new HarHabituchWrapper.Covers();
        c.SECONDARY_BRANCH = branch;
        return c;
    }

    @IsTest
    static void testResolver() {
        // ============================
        // SETUP: RUN AS STANDARD USER
        // ============================
        UserWithPermissionSet.createUserWithAssignedPermissionSet();

        User u = [
            SELECT Id, Username, Alias
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(u) {
            {
                // VEHICLE: Mandatory_Only
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('רכב חובה')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    true
                );
                System.assertNotEquals(
                    null,
                    rtId,
                    'Mandatory_Only should return RT ID'
                );
            }

            {
                // VEHICLE: Comprehensive_Only
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('ביטוח מקיף')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    true
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // VEHICLE: Third_Party_Only
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('ביטוח צד ג')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    true
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // VEHICLE: Mandatory + Comprehensive
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('רכב חובה'),
                    makeCover('ביטוח מקיף')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    true
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // HOME: Structure_Only
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('ביטוח מבנה')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    true
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // HOME: Contents_Only
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('ביטוח תכולה')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    true
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // HOME: Structure_and_Contents
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('ביטוח מבנה ותכולה')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    true
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // GENERIC CATEGORY: Health
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('מחלות קשות')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    false
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // GENERIC CATEGORY: Life Insurance
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('ביטוח חיים למקרה מוות')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    false
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // GENERIC CATEGORY: Long Term Care
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('תרופות - הרחבה')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    false
                );
                System.assertNotEquals(null, rtId);
            }

            {
                // DEFAULT fallback (unknown branch)
                List<HarHabituchWrapper.Covers> covers = new List<HarHabituchWrapper.Covers>{
                    makeCover('UNKNOWN BRANCH')
                };

                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    covers,
                    false
                );
                System.assertNotEquals(null, rtId);
            }

            {
                Id rtId = HarHabituchRecordTypeResolver.resolvePolicyRecordType(
                    new List<HarHabituchWrapper.Covers>(),
                    false
                );
                System.assertNotEquals(null, rtId);
            }
        }
    }
}