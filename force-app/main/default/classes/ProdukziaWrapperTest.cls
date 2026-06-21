@IsTest
public class ProdukziaWrapperTest {
    @TestSetup
    static void setupTestData() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();

        // System.runAs avoids MIXED_DML_OPERATION after PermissionSetAssignment inserts.
        // Running as the current test-framework admin satisfies the Insurance Companies validation rule.
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Id insuranceRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier1 = new Account(
                Name = 'Test Carrier 1',
                Vat_Number__c = '123456789',
                Carrier_Email__c = 'carrier1@test.com',
                Mobile_Phone__c = '0500000001',
                RecordTypeId = insuranceRecordTypeId
            );
            insert carrier1;

            Account carrier2 = new Account(
                Name = 'Default Carrier',
                Vat_Number__c = '100000009',
                Carrier_Email__c = 'carrier2@test.com',
                Mobile_Phone__c = '0500000002',
                RecordTypeId = insuranceRecordTypeId
            );
            insert carrier2;
        }
    }

    @IsTest
    static void testGetCarrierIdWithValidVatNumber() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Test case: valid VAT number
                // Create test Account records

                Account carrier = ProdukziaWrapper.getCarrierId('123456789');
                System.assertNotEquals(
                    null,
                    carrier,
                    'Carrier should not be null for a valid VAT number.'
                );
                System.assertEquals(
                    '123456789',
                    carrier.Vat_Number__c,
                    'Carrier VAT number should match the input.'
                );
            }
        }
    }

    @IsTest
    static void testGetCarrierIdWithPartialName() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Test case: partial name match
                Account carrier = ProdukziaWrapper.getCarrierId('Test Carrier');
                System.assertNotEquals(
                    null,
                    carrier,
                    'Carrier should not be null for a valid name match.'
                );
                System.assertEquals(
                    'Test Carrier 1',
                    carrier.Name,
                    'Carrier name should match the input.'
                );
            }
        }
    }

    @IsTest
    static void testGetCarrierIdReturnsNullWhenNoMatch() {
        // The placeholder VAT '100000009' fallback was removed — unresolved
        // carriers must return null so callers can record the miss instead of
        // silently linking to a sentinel Account.
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account carrier = ProdukziaWrapper.getCarrierId('Nonexistent');
                System.assertEquals(
                    null,
                    carrier,
                    'Unresolved carrier name must return null (no placeholder fallback).'
                );
            }
        }
    }

    @IsTest
    static void testGetCarrierIdWithNullValue() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account carrier = ProdukziaWrapper.getCarrierId(null);
                System.assertEquals(
                    null,
                    carrier,
                    'Null input must return null.'
                );
            }
        }
    }

    /**
     * Verifies the normalized fallback handles the IDI / "איי. די. איי."
     * drift that was the root cause of orphaned Har Habituch policies in BMC.
     * Har Habituch sends the company name with spaces between the initials'
     * periods; BMC's Account.Name has no spaces. After normalization both
     * sides collapse and match.
     */
    @IsTest
    static void testGetCarrierIdMatchesAcrossPunctuationDrift() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Id insuranceRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();
            insert new Account(
                Name = 'איי.די.איי. חברה לביטוח בע"מ',
                Vat_Number__c = '513910703',
                Carrier_Email__c = 'idi@test.com',
                Mobile_Phone__c = '0500000003',
                RecordTypeId = insuranceRecordTypeId
            );
        }
        // Reset the cached carrier list so the test sees the new Account.
        ProdukziaWrapper.cachedCarriers = null;
        System.runAs(user) {
            Account carrier = ProdukziaWrapper.getCarrierId(
                'איי. די. איי. חברה לביטוח בע"מ'
            );
            System.assertNotEquals(
                null,
                carrier,
                'Punctuation drift between source and Account name must still match.'
            );
            System.assertEquals(
                '513910703',
                carrier.Vat_Number__c,
                'Normalized fallback resolved the wrong carrier.'
            );
        }
    }

    @IsTest
    static void testGetCarrierIdWithNoMatchingCarrier() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];

            // Delete the default carrier as admin — Insurance Company records are admin-only
            delete [
                SELECT Id
                FROM Account
                WHERE Vat_Number__c = '100000009'
            ];

            System.runAs(user) {
                Account carrier = ProdukziaWrapper.getCarrierId('Nonexistent');
                System.assertEquals(
                    null,
                    carrier,
                    'Carrier should be null when no matching carrier exists.'
                );
            }
        }
    }

    @IsTest
    static void testPoliciesRequestStructure() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a PoliciesRequest instance
                ProdukziaWrapper.PoliciesRequest request = new ProdukziaWrapper.PoliciesRequest();
                request.loadIdentifierId = '12345';
                request.carrierId = '100000009';
                request.payloadData = new List<ProdukziaWrapper.PolicyPayload>();

                // Add a PolicyPayload to the payloadData list
                ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
                payload.MPR_MEFITZ_BE_YATZRAN = 'Test Manufacturer';
                payload.MISPAR_POLISA_O_HESHBON = 'Policy123';
                payload.SUG_MUTZAR_PENSIONI = 'Pension Product';
                request.payloadData.add(payload);

                // Assertions
                System.assertEquals(
                    '12345',
                    request.loadIdentifierId,
                    'Load Identifier ID should match.'
                );
                System.assertEquals(
                    '100000009',
                    request.carrierId,
                    'Carrier should match.'
                );
                System.assertEquals(
                    1,
                    request.payloadData.size(),
                    'Payload data should contain one item.'
                );
                System.assertEquals(
                    'Policy123',
                    request.payloadData[0].MISPAR_POLISA_O_HESHBON,
                    'Policy number should match.'
                );
            }
        }
    }

    @IsTest
    static void testPolicyPayloadStructure() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a PolicyPayload instance
                ProdukziaWrapper.PolicyPayload payload = new ProdukziaWrapper.PolicyPayload();
                payload.MPR_MEFITZ_BE_YATZRAN = 'Test Manufacturer';
                payload.MISPAR_POLISA_O_HESHBON = 'Policy123';
                payload.PREMIUM = '100.50';

                // Assertions
                System.assertEquals(
                    'Test Manufacturer',
                    payload.MPR_MEFITZ_BE_YATZRAN,
                    'Manufacturer should match.'
                );
                System.assertEquals(
                    'Policy123',
                    payload.MISPAR_POLISA_O_HESHBON,
                    'Policy number should match.'
                );
                System.assertEquals(
                    '100.50',
                    payload.PREMIUM,
                    'Premium should match.'
                );
            }
        }
    }

    @IsTest
    static void testYeshutLakoachStructure() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a YeshutLakoach instance
                ProdukziaWrapper.YeshutLakoach lakoach = new ProdukziaWrapper.YeshutLakoach();
                lakoach.MISPAR_ZIHUY_LAKOACH = '123456789';
                lakoach.SHEM_PRATI = 'John';
                lakoach.SHEM_MISHPACHA = 'Doe';

                // Assertions
                System.assertEquals(
                    '123456789',
                    lakoach.MISPAR_ZIHUY_LAKOACH,
                    'Customer ID should match.'
                );
                System.assertEquals(
                    'John',
                    lakoach.SHEM_PRATI,
                    'First name should match.'
                );
                System.assertEquals(
                    'Doe',
                    lakoach.SHEM_MISHPACHA,
                    'Last name should match.'
                );
            }
        }
    }

    @IsTest
    static void testYeshutMevutachStructure() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a YeshutMevutach instance
                ProdukziaWrapper.YeshutMevutach mevutach = new ProdukziaWrapper.YeshutMevutach();
                mevutach.MISPAR_ZIHUY_LAKOACH = '987654321';
                mevutach.SHEM_PRATI = 'Jane';
                mevutach.SHEM_MISHPACHA = 'Smith';
                mevutach.SHEM_RECHOV = 'Main St';
                mevutach.MISPAR_BAIT = '10';

                // Assertions
                System.assertEquals(
                    '987654321',
                    mevutach.MISPAR_ZIHUY_LAKOACH,
                    'Insured ID should match.'
                );
                System.assertEquals(
                    'Jane',
                    mevutach.SHEM_PRATI,
                    'First name should match.'
                );
                System.assertEquals(
                    'Smith',
                    mevutach.SHEM_MISHPACHA,
                    'Last name should match.'
                );
                System.assertEquals(
                    'Main St',
                    mevutach.SHEM_RECHOV,
                    'Street name should match.'
                );
                System.assertEquals(
                    '10',
                    mevutach.MISPAR_BAIT,
                    'House number should match.'
                );
            }
        }
    }

    @IsTest
    static void testKisuiStructure() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a Kisui instance
                ProdukziaWrapper.Kisui kisui = new ProdukziaWrapper.Kisui();
                kisui.SHEM_KISUI_YATZRAN = 'Test Coverage';
                kisui.KOD_NISPACH_KISUY = 'COV123';
                kisui.PREMIUM = '200.75';

                // Assertions
                System.assertEquals(
                    'Test Coverage',
                    kisui.SHEM_KISUI_YATZRAN,
                    'Coverage name should match.'
                );
                System.assertEquals(
                    'COV123',
                    kisui.KOD_NISPACH_KISUY,
                    'Coverage code should match.'
                );
                System.assertEquals(
                    '200.75',
                    kisui.PREMIUM,
                    'Premium should match.'
                );
            }
        }
    }
}