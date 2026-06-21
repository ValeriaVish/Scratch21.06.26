@isTest
private class CreateLeadLwcControllerTest {
    @TestSetup
    static void setup() {
        Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        Account agency = new Account(
            Name = 'Test Agency',
            RecordTypeId = agencyRtId,
            Mobile_Phone__c = '0501112233'
        );
        insert agency;

        Id generalRtId = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
            .get('General')
            .getRecordTypeId();
        Finance_Consult__c fc = new Finance_Consult__c(
            Name = 'Existing Lead',
            First_Name__c = 'Existing',
            Last_Name__c = 'Lead',
            Mobile_Phone__c = '0501234567',
            Phone__c = '0501234567',
            Status__c = 'New',
            RecordTypeId = generalRtId
        );
        insert fc;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getProfitCenters
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getProfitCenters_returns_agencies() {
        List<Map<String, String>> result = CreateLeadLwcController.getProfitCenters();

        System.assert(result.size() > 0, 'Should return at least one agency');
        System.assertNotEquals(null, result[0].get('value'));
        System.assertNotEquals(null, result[0].get('label'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getOfferRecordTypes
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getOfferRecordTypes_returns_list() {
        List<Map<String, String>> result = CreateLeadLwcController.getOfferRecordTypes();

        // Just verify it doesn't throw and returns a list (could be empty in some scratch orgs)
        System.assertNotEquals(null, result);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // checkDuplicates
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_checkDuplicates_blank_phone_returns_empty() {
        List<Map<String, String>> result = CreateLeadLwcController.checkDuplicates(
            ''
        );
        System.assertEquals(0, result.size());

        List<Map<String, String>> result2 = CreateLeadLwcController.checkDuplicates(
            null
        );
        System.assertEquals(0, result2.size());
    }

    @isTest
    static void test_checkDuplicates_finds_existing_lead() {
        List<Map<String, String>> result = CreateLeadLwcController.checkDuplicates(
            '0501234567'
        );

        System.assert(
            result.size() > 0,
            'Should find the existing lead by phone'
        );
        System.assertEquals('Existing Lead', result[0].get('name'));
    }

    @isTest
    static void test_checkDuplicates_no_match_returns_empty() {
        List<Map<String, String>> result = CreateLeadLwcController.checkDuplicates(
            '0599999999'
        );
        System.assertEquals(0, result.size());
    }

    // ─────────────────────────────────────────────────────────────────────────
    // createLead
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_createLead_success_no_offers() {
        Test.startTest();
        Map<String, Object> result = CreateLeadLwcController.createLead(
            'Yossi',
            'Cohen',
            '0521111111',
            'yossi@test.com',
            '123456789',
            Date.newInstance(1985, 3, 15),
            Date.newInstance(2020, 1, 1),
            null,
            new List<String>()
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        System.assertNotEquals(null, result.get('recordId'));

        Finance_Consult__c fc = [
            SELECT Id, First_Name__c, Last_Name__c, Mobile_Phone__c, Status__c
            FROM Finance_Consult__c
            WHERE Id = :(Id) result.get('recordId')
        ];
        System.assertEquals('Yossi', fc.First_Name__c);
        System.assertEquals('Cohen', fc.Last_Name__c);
        System.assertEquals('0521111111', fc.Mobile_Phone__c);
        System.assertEquals('New', fc.Status__c);
    }

    @isTest
    static void test_createLead_success_with_offers() {
        List<RecordType> rts = [
            SELECT Id
            FROM RecordType
            WHERE
                SobjectType = 'ProFin__Offer__c'
                AND DeveloperName != 'Bafi'
                AND IsActive = TRUE
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (rts.isEmpty()) {
            return; // No offer record types available in this org, skip
        }

        Test.startTest();
        Map<String, Object> result = CreateLeadLwcController.createLead(
            'Dana',
            'Levi',
            '0522222222',
            'dana@test.com',
            '987654321',
            null,
            null,
            null,
            new List<String>{ rts[0].Id }
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        Id fcId = (Id) result.get('recordId');

        List<Offer__c> offers = [SELECT Id FROM Offer__c WHERE Lead__c = :fcId];
        System.assertEquals(
            1,
            offers.size(),
            'One offer should have been created'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // createOffersForExisting
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_createOffersForExisting_no_offers() {
        Finance_Consult__c fc = [SELECT Id FROM Finance_Consult__c LIMIT 1];

        Test.startTest();
        Map<String, Object> result = CreateLeadLwcController.createOffersForExisting(
            fc.Id,
            'Existing',
            'Lead',
            '0501234567',
            'existing@test.com',
            new List<String>()
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        System.assertEquals(fc.Id, (Id) result.get('recordId'));
    }

    @isTest
    static void test_createOffersForExisting_invalid_id_returns_error() {
        Test.startTest();
        Map<String, Object> result = CreateLeadLwcController.createOffersForExisting(
            'badIdString',
            'First',
            'Last',
            '0501112233',
            null,
            new List<String>()
        );
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        System.assertNotEquals(null, result.get('error'));
    }
}