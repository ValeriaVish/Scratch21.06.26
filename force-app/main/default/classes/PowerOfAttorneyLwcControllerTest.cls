@isTest
private class PowerOfAttorneyLwcControllerTest {
    // ─────────────────────────────────────────────────────────────────────────
    // Test data helpers
    // ─────────────────────────────────────────────────────────────────────────
    private static Contact createContact() {
        Account acc = new Account(Name = 'Test Household');
        insert acc;

        Contact c = new Contact(
            FirstName = 'Avi',
            LastName = 'Israeli',
            AccountId = acc.Id,
            MobilePhone = '0501112233',
            Email = 'avi@test.com',
            Birthdate = Date.newInstance(1985, 3, 15)
        );
        insert c;
        return c;
    }

    private static void seedMessagingCredits() {
        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        s.SMS_Credits_Remaining__c = 100;
        s.WhatsApp_Credits_Remaining__c = 100;
        s.Is_Blocked__c = false;
        upsert s;
    }

    private static Finance_Consult__c createFinanceConsult() {
        Id generalRtId = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
            .get('General')
            .getRecordTypeId();

        Finance_Consult__c fc = new Finance_Consult__c(
            Name = 'Roni Cohen',
            First_Name__c = 'Roni',
            Last_Name__c = 'Cohen',
            Mobile_Phone__c = '0522223344',
            Email__c = 'roni@test.com',
            Status__c = 'New',
            RecordTypeId = generalRtId
        );
        insert fc;
        return fc;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getContactData — Contact record
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getContactData_contact() {
        Contact c = createContact();

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.getContactData(
            c.Id
        );
        Test.stopTest();

        System.assertEquals('Contact', result.get('objectType'));
        System.assertEquals('Avi Israeli', result.get('name'));
        System.assertEquals('avi@test.com', result.get('email'));
        System.assertEquals(true, result.get('hasBirthdate'));
        System.assertNotEquals(null, result.get('familyMembers'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getContactData — Finance_Consult__c record
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getContactData_finance_consult() {
        Finance_Consult__c fc = createFinanceConsult();

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.getContactData(
            fc.Id
        );
        Test.stopTest();

        System.assert(
            ((String) result.get('objectType')).contains('Finance_Consult'),
            'objectType should contain Finance_Consult'
        );
        System.assertEquals('Roni Cohen', result.get('name'));
        System.assertEquals('roni@test.com', result.get('email'));
        System.assertEquals(false, result.get('hasBirthdate'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getContactData — nispah flags
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getContactData_nispah_flags_start_false() {
        Contact c = createContact();

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.getContactData(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(false, result.get('nispahAExists'));
        System.assertEquals(false, result.get('nispahBExists'));
        System.assertEquals(false, result.get('nispahEExists'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getContactData — with existing Request_Log
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getContactData_detects_existing_nispah() {
        Contact c = createContact();

        Id signingRtId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Signing_Documents')
            .getRecordTypeId();

        Request_Log__c log = new Request_Log__c(
            RecordTypeId = signingRtId,
            Insured_Person__c = c.Id,
            Power_Of_Attorney_Type__c = '2',
            Document_Link__c = 'https://example.com/doc'
        );
        insert log;

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.getContactData(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(true, result.get('nispahAExists'));
        System.assertEquals(false, result.get('nispahBExists'));
        System.assertEquals(
            'https://example.com/doc',
            result.get('documentLink')
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // sendPowerOfAttorney — happy path
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_sendPowerOfAttorney_success() {
        Finance_Consult__c fc = createFinanceConsult();

        Test.setMock(HttpCalloutMock.class, new MockOkResponse());

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.sendPowerOfAttorney(
            fc.Id,
            true,
            false,
            false,
            false,
            false,
            true,
            new List<String>(),
            null,
            false
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
    }

    @isTest
    static void test_sendPowerOfAttorney_contact_record() {
        Contact c = createContact();
        seedMessagingCredits();

        Test.setMock(HttpCalloutMock.class, new MockOkResponse());

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.sendPowerOfAttorney(
            c.Id,
            false,
            true,
            true,
            true,
            true,
            false,
            new List<String>(),
            null,
            false
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getRequestLogs
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getRequestLogs_empty_when_no_logs() {
        Contact c = createContact();

        Test.startTest();
        List<Map<String, Object>> result = PowerOfAttorneyLwcController.getRequestLogs(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(0, result.size());
    }

    @isTest
    static void test_getRequestLogs_returns_logs() {
        Contact c = createContact();

        Id signingRtId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Signing_Documents')
            .getRecordTypeId();

        Request_Log__c log = new Request_Log__c(
            RecordTypeId = signingRtId,
            Insured_Person__c = c.Id,
            Power_Of_Attorney_Type__c = '3',
            Signing_Document_Status__c = 'Pending Signature'
        );
        insert log;

        Test.startTest();
        List<Map<String, Object>> result = PowerOfAttorneyLwcController.getRequestLogs(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(1, result.size());
        System.assertEquals('Pending Signature', result[0].get('status'));
        System.assertEquals('3', result[0].get('type'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // sendPowerOfAttorney — no channel selected -> credit gate is skipped
    // (link-only is one such no-channel case)
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_sendPowerOfAttorney_noChannel_skips_credit_gate() {
        Contact c = createContact();
        // No channel selected (sms & whatsapp false) -> credit gate must not fire,
        // even though no messaging credits are seeded.
        Test.setMock(HttpCalloutMock.class, new MockOkResponse());

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.sendPowerOfAttorney(
            c.Id,
            true, // nispahA
            false,
            false,
            false, // whatsapp
            false, // sms
            false, // email
            new List<String>(),
            null,
            true // linkOnly
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getContactData — a generated-only log marks Exists but not Sent
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getContactData_generated_not_sent() {
        Contact c = createContact();

        Id signingRtId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Signing_Documents')
            .getRecordTypeId();

        insert new Request_Log__c(
            RecordTypeId = signingRtId,
            Insured_Person__c = c.Id,
            Power_Of_Attorney_Type__c = '2',
            Document_Link__c = 'https://example.com/fill',
            Send_via_Email__c = false,
            Send_via_SMS__c = false,
            Send_via_WhatsApp__c = false
        );

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.getContactData(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(true, result.get('nispahAExists'));
        System.assertEquals(false, result.get('nispahASent'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getContactData — a sent log marks both Exists and Sent
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getContactData_sent_marks_sent() {
        Contact c = createContact();

        Id signingRtId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Signing_Documents')
            .getRecordTypeId();

        insert new Request_Log__c(
            RecordTypeId = signingRtId,
            Insured_Person__c = c.Id,
            Power_Of_Attorney_Type__c = '2',
            Document_Link__c = 'https://example.com/fill',
            Send_via_WhatsApp__c = true
        );

        Test.startTest();
        Map<String, Object> result = PowerOfAttorneyLwcController.getContactData(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(true, result.get('nispahAExists'));
        System.assertEquals(true, result.get('nispahASent'));
    }

    private class MockOkResponse implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status":"ok"}');
            res.setStatusCode(200);
            return res;
        }
    }
}