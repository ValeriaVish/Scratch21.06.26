@isTest
private class SendFormsLinkControllerTest {
    private static final String FORMS_BASE = 'https://produtivefinance-forms.vercel.app';

    // ─────────────────────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────────────────────
    private static void setOrgSlug(String slug) {
        Forms_Config__c cfg = new Forms_Config__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            Slug__c = slug
        );
        upsert cfg;
    }

    private static Contact createContact(
        String firstName,
        String lastName,
        String email,
        String phone
    ) {
        Account acc = new Account(Name = 'Test Household');
        insert acc;

        Contact c = new Contact(
            FirstName = firstName,
            LastName = lastName,
            AccountId = acc.Id,
            Email = email,
            MobilePhone = phone,
            Birthdate = Date.newInstance(1985, 3, 15)
        );
        insert c;
        return c;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // sendMultiChannel
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_sendMultiChannel_no_slug_returns_error() {
        setOrgSlug(null);

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendMultiChannel(
            '0501112233',
            'test@test.com',
            false,
            false,
            false
        );
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        System.assertNotEquals(null, result.get('error'));
    }

    @isTest
    static void test_sendMultiChannel_whatsapp_and_sms() {
        setOrgSlug('test-agency');

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendMultiChannel(
            '0501112233',
            'test@test.com',
            true,
            true,
            false
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        String url = (String) result.get('url');
        System.assert(
            url.startsWith(FORMS_BASE + '/a/test-agency'),
            'URL should start with base + slug'
        );
        System.assert(url.contains('phone='), 'URL should contain phone param');
        System.assert(url.contains('email='), 'URL should contain email param');
        String channels = (String) result.get('sentChannels');
        System.assert(
            channels.contains('WhatsApp'),
            'WhatsApp channel should be listed'
        );
        System.assert(channels.contains('SMS'), 'SMS channel should be listed');
    }

    @isTest
    static void test_sendMultiChannel_via_email() {
        setOrgSlug('my-agency');

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendMultiChannel(
            null,
            'send@test.com',
            false,
            false,
            true
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        String url = (String) result.get('url');
        System.assert(url.contains('email='), 'URL should contain email param');
    }

    @isTest
    static void test_sendMultiChannel_no_phone_or_email() {
        setOrgSlug('slug-only');

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendMultiChannel(
            null,
            null,
            false,
            false,
            false
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        String url = (String) result.get('url');
        System.assertEquals(
            FORMS_BASE + '/a/slug-only',
            url,
            'URL should not have query params'
        );
    }

    @isTest
    static void test_sendMultiChannel_whatsapp_skipped_without_phone() {
        setOrgSlug('my-agency');

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendMultiChannel(
            null,
            'test@test.com',
            true,
            true,
            false
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        String channels = (String) result.get('sentChannels');
        System.assert(
            String.isBlank(channels),
            'No channels should be sent without phone for WhatsApp/SMS'
        );
    }

    @isTest
    static void test_sendMultiChannel_email_skipped_without_address() {
        setOrgSlug('my-agency');

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendMultiChannel(
            '0501112233',
            null,
            false,
            false,
            true
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        String channels = (String) result.get('sentChannels');
        System.assert(
            String.isBlank(channels),
            'Email channel should not be sent without email address'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // sendSigningLink
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_sendSigningLink_no_slug_returns_error() {
        setOrgSlug(null);
        Contact c = createContact(
            'Avi',
            'Israeli',
            'avi@test.com',
            '0501112233'
        );

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendSigningLink(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        System.assertNotEquals(null, result.get('error'));
    }

    @isTest
    static void test_sendSigningLink_no_email_returns_error() {
        setOrgSlug('test-slug');
        Contact c = createContact('Benny', 'Levi', null, '0522223344');

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendSigningLink(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        System.assertNotEquals(null, result.get('error'));
    }

    @isTest
    static void test_sendSigningLink_success() {
        setOrgSlug('agency-slug');
        Contact c = createContact('Dana', 'Bar', 'dana@test.com', '0533334455');

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendSigningLink(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        String url = (String) result.get('url');
        System.assert(url.contains('agency-slug'), 'URL should contain slug');
        System.assert(
            url.contains('firstName='),
            'URL should contain firstName param'
        );
        System.assert(url.contains('email='), 'URL should contain email param');
        System.assert(
            url.contains('birthDate='),
            'URL should contain birthDate param'
        );
    }

    @isTest
    static void test_sendSigningLink_includes_id_issue_date() {
        setOrgSlug('agency-slug');

        Account acc = new Account(Name = 'Test Household');
        insert acc;

        Contact c = new Contact(
            FirstName = 'Yael',
            LastName = 'Dahan',
            AccountId = acc.Id,
            Email = 'yael@test.com',
            MobilePhone = '0544445566',
            Birthdate = Date.newInstance(1990, 1, 20),
            ProFin__Id_Issue_Date__c = Date.newInstance(2022, 5, 10)
        );
        insert c;

        Test.startTest();
        Map<String, Object> result = SendFormsLinkController.sendSigningLink(
            c.Id
        );
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        String url = (String) result.get('url');
        System.assert(
            url.contains('idIssueDate='),
            'URL should contain idIssueDate param'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // getFormsUrl
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_getFormsUrl_no_slug_returns_null() {
        setOrgSlug(null);
        Contact c = createContact('Noa', 'Katz', 'noa@test.com', '0544445566');

        Test.startTest();
        String url = SendFormsLinkController.getFormsUrl(c.Id);
        Test.stopTest();

        System.assertEquals(null, url);
    }

    @isTest
    static void test_getFormsUrl_returns_prefilled_url() {
        setOrgSlug('prefill-agency');
        Contact c = createContact(
            'Gal',
            'Shapiro',
            'gal@test.com',
            '0555556677'
        );

        Test.startTest();
        String url = SendFormsLinkController.getFormsUrl(c.Id);
        Test.stopTest();

        System.assertNotEquals(null, url);
        System.assert(
            url.startsWith(FORMS_BASE + '/a/prefill-agency'),
            'URL should contain slug path'
        );
        System.assert(url.contains('phone='), 'URL should contain phone');
        System.assert(
            url.contains('firstName='),
            'URL should contain firstName'
        );
        System.assert(url.contains('email='), 'URL should contain email');
    }

    @isTest
    static void test_getFormsUrl_uses_phone_when_mobile_blank() {
        setOrgSlug('agency-x');

        Account acc = new Account(Name = 'Acc');
        insert acc;
        Contact c = new Contact(
            FirstName = 'Eyal',
            LastName = 'Mizrahi',
            AccountId = acc.Id,
            Email = 'eyal@test.com',
            Phone = '036667788'
        );
        insert c;

        Test.startTest();
        String url = SendFormsLinkController.getFormsUrl(c.Id);
        Test.stopTest();

        System.assert(
            url.contains('phone='),
            'Should include phone param from Phone field'
        );
    }

    @isTest
    static void test_getFormsUrl_includes_national_id() {
        setOrgSlug('agency-x');

        Account acc = new Account(Name = 'Acc');
        insert acc;
        Contact c = new Contact(
            FirstName = 'Tal',
            LastName = 'Rosen',
            AccountId = acc.Id,
            Email = 'tal@test.com',
            ProFin__National_ID__c = '123456789'
        );
        insert c;

        Test.startTest();
        String url = SendFormsLinkController.getFormsUrl(c.Id);
        Test.stopTest();

        System.assert(
            url.contains('idNumber='),
            'URL should contain idNumber param'
        );
    }
}