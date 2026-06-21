@isTest
public class UserSettingsControllerTest {
    private static Id getAgencyRecordTypeId() {
        return Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
    }

    @isTest
    static void test_getUserSettings_returnsCurrentUser() {
        Test.startTest();
        User u = UserSettingsController.getUserSettings();
        Test.stopTest();

        System.assertEquals(
            UserInfo.getUserId(),
            u.Id,
            'Should return the current user'
        );
        System.assert(u.Name != null, 'Name should be populated');
    }

    @isTest
    static void test_saveUserSettings_noVat_returnsSuccess() {
        Test.startTest();
        Map<String, Object> result = UserSettingsController.saveUserSettings(
            null,
            'Tel Aviv',
            'Main St',
            '5',
            '050-1234567',
            '12345'
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.get('success'),
            'Should return success=true'
        );
        System.assert(
            !result.containsKey('profitCenterName'),
            'Should not have profitCenterName when no VAT'
        );
        System.assert(
            !result.containsKey('profitCenterWarning'),
            'Should not have warning when no VAT'
        );
    }

    @isTest
    static void test_saveUserSettings_withVatMatching_returnsProfitCenterName() {
        Account agency = new Account(
            Name = 'Test Agency',
            RecordTypeId = getAgencyRecordTypeId(),
            Vat_Number__c = '987654321',
            Mobile_Phone__c = '050-1234567'
        );
        insert agency;

        Test.startTest();
        Map<String, Object> result = UserSettingsController.saveUserSettings(
            '987654321',
            'Haifa',
            'Herzl St',
            '10',
            '052-9999999',
            '31000'
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.get('success'),
            'Should return success=true'
        );
        System.assertEquals(
            'Test Agency',
            result.get('profitCenterName'),
            'Should return the matched agency name'
        );
    }

    @isTest
    static void test_saveUserSettings_withVatNotMatching_returnsWarning() {
        Test.startTest();
        Map<String, Object> result = UserSettingsController.saveUserSettings(
            '000000001',
            'Jerusalem',
            'Jaffa St',
            '1',
            '053-1111111',
            '91000'
        );
        Test.stopTest();

        System.assertEquals(
            true,
            result.get('success'),
            'Should return success=true'
        );
        System.assert(
            result.containsKey('profitCenterWarning'),
            'Should have warning when VAT not found'
        );
    }

    @isTest
    static void test_getProfitCenterStatus_noVat_returnsMissing() {
        // Clear VAT on current user first
        User u = new User(Id = UserInfo.getUserId());
        u.ProFin__Agency_Vat_Number__c = null;
        update u;

        Test.startTest();
        Map<String, Object> result = UserSettingsController.getProfitCenterStatus();
        Test.stopTest();

        System.assertEquals(
            'missing',
            result.get('status'),
            'Status should be missing when no VAT'
        );
    }

    @isTest
    static void test_getProfitCenterStatus_vatNotFound_returnsNotFound() {
        User u = new User(Id = UserInfo.getUserId());
        u.ProFin__Agency_Vat_Number__c = '111111111';
        update u;

        Test.startTest();
        Map<String, Object> result = UserSettingsController.getProfitCenterStatus();
        Test.stopTest();

        System.assertEquals(
            'not_found',
            result.get('status'),
            'Status should be not_found when no agency matches'
        );
    }

    @isTest
    static void test_getProfitCenterStatus_vatFound_returnsConnected() {
        Account agency = new Account(
            Name = 'Connected Agency',
            RecordTypeId = getAgencyRecordTypeId(),
            Vat_Number__c = '222333444',
            Mobile_Phone__c = '050-2222222'
        );
        insert agency;

        User u = new User(Id = UserInfo.getUserId());
        u.ProFin__Agency_Vat_Number__c = '222333444';
        update u;

        Test.startTest();
        Map<String, Object> result = UserSettingsController.getProfitCenterStatus();
        Test.stopTest();

        System.assertEquals(
            'connected',
            result.get('status'),
            'Status should be connected when agency matches'
        );
        System.assertEquals(
            'Connected Agency',
            result.get('name'),
            'Should return agency name'
        );
    }

    @isTest
    static void test_getAgencyAccounts_returnsAgencies() {
        Account agency = new Account(
            Name = 'Agency For List',
            RecordTypeId = getAgencyRecordTypeId(),
            Vat_Number__c = '555666777',
            Mobile_Phone__c = '050-3333333'
        );
        insert agency;

        Test.startTest();
        List<Account> agencies = UserSettingsController.getAgencyAccounts();
        Test.stopTest();

        System.assert(agencies != null, 'Should return a list');
        Boolean found = false;
        for (Account a : agencies) {
            if (a.Vat_Number__c == '555666777') {
                found = true;
            }
        }
        System.assert(found, 'Should find the inserted agency with VAT');
    }

    @isTest
    static void test_linkProfitCenter_setsVat() {
        Account agency = new Account(
            Name = 'Agency To Link',
            RecordTypeId = getAgencyRecordTypeId(),
            Vat_Number__c = '777888999',
            Mobile_Phone__c = '050-4444444'
        );
        insert agency;

        Test.startTest();
        UserSettingsController.linkProfitCenter(agency.Id);
        Test.stopTest();

        User u = [
            SELECT ProFin__Agency_Vat_Number__c
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
        System.assertEquals(
            '777888999',
            u.ProFin__Agency_Vat_Number__c,
            'VAT should be set from linked agency'
        );
    }

    @isTest
    static void test_linkProfitCenter_noVat_throwsException() {
        Account agency = new Account(
            Name = 'Agency No VAT',
            RecordTypeId = getAgencyRecordTypeId(),
            Mobile_Phone__c = '050-5555555'
        );
        insert agency;

        Boolean caughtException = false;
        Test.startTest();
        try {
            UserSettingsController.linkProfitCenter(agency.Id);
        } catch (AuraHandledException e) {
            caughtException = true;
        }
        Test.stopTest();

        System.assert(
            caughtException,
            'Should throw AuraHandledException when agency has no VAT'
        );
    }

    @isTest
    static void test_getLicenseFile_noFiles_returnsNull() {
        Test.startTest();
        ContentVersion result = UserSettingsController.getLicenseFile();
        Test.stopTest();

        System.assertEquals(
            null,
            result,
            'Should return null when user has no files'
        );
    }

    @isTest
    static void test_getLicenseFile_withFile_returnsVersion() {
        // Use FirstPublishLocationId = current user so Salesforce auto-creates the ContentDocumentLink
        ContentVersion cv = new ContentVersion(
            Title = 'License File',
            PathOnClient = 'license.pdf',
            VersionData = Blob.valueOf('test content'),
            Origin = 'H',
            FirstPublishLocationId = UserInfo.getUserId()
        );
        insert cv;

        Test.startTest();
        ContentVersion result = UserSettingsController.getLicenseFile();
        Test.stopTest();

        System.assertNotEquals(
            null,
            result,
            'Should return the content version'
        );
        System.assertEquals(
            'License File',
            result.Title,
            'Should return the correct file'
        );
    }

    @isTest
    static void test_deleteLicenseFile_withFile_deletesDocument() {
        ContentVersion cv = new ContentVersion(
            Title = 'Delete Me',
            PathOnClient = 'deleteme.pdf',
            VersionData = Blob.valueOf('delete content'),
            Origin = 'H',
            FirstPublishLocationId = UserInfo.getUserId()
        );
        insert cv;

        cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        Id docId = cv.ContentDocumentId;

        Test.startTest();
        UserSettingsController.deleteLicenseFile();
        Test.stopTest();

        List<ContentDocument> remaining = [
            SELECT Id
            FROM ContentDocument
            WHERE Id = :docId
        ];
        System.assert(remaining.isEmpty(), 'ContentDocument should be deleted');
    }

    @isTest
    static void test_deleteLicenseFile_noFiles_doesNotThrow() {
        Test.startTest();
        UserSettingsController.deleteLicenseFile();
        Test.stopTest();
        System.assert(true, 'Should not throw when no files to delete');
    }
}