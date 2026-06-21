@isTest
private class FormsSetupControllerTest {
    private static final String TEST_SITE_URL = 'https://test-site.example.com';

    private class SaveSlugMock implements HttpCalloutMock {
        Integer statusCode;
        String body;
        SaveSlugMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest req) {
            System.assertEquals('POST', req.getMethod());
            System.assert(req.getEndpoint().endsWith('/api/agencies'));
            HttpResponse res = new HttpResponse();
            res.setStatusCode(statusCode);
            res.setBody(body == null ? '' : body);
            return res;
        }
    }

    @isTest
    static void test_saveSlug_blank_returns_error() {
        Test.startTest();
        Map<String, Object> result = FormsSetupController.saveSlug('   ');
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        System.assertNotEquals(null, result.get('error'));
    }

    @isTest
    static void test_saveSlug_no_site_returns_error() {
        FormsSetupController.testSimulateNoSite = true;
        Test.startTest();
        Map<String, Object> result = FormsSetupController.saveSlug('my-slug');
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        System.assert(
            ((String) result.get('error')).contains('Site'),
            'Error should mention Site requirement'
        );
    }

    @isTest
    static void test_saveSlug_success_persists_custom_setting() {
        FormsSetupController.testSiteUrlOverride = TEST_SITE_URL;
        Test.setMock(
            HttpCalloutMock.class,
            new SaveSlugMock(201, '{"data":{"_id":"abc","slug":"test-slug"}}')
        );

        Test.startTest();
        Map<String, Object> result = FormsSetupController.saveSlug('test-slug');
        Test.stopTest();

        System.assertEquals(true, result.get('success'));
        System.assertEquals('test-slug', result.get('slug'));
        Forms_Config__c cfg = Forms_Config__c.getOrgDefaults();
        System.assertEquals(
            'test-slug',
            cfg.Slug__c,
            'Slug should be persisted on success'
        );
    }

    @isTest
    static void test_saveSlug_conflict_surfaces_vercel_message() {
        FormsSetupController.testSiteUrlOverride = TEST_SITE_URL;
        Test.setMock(
            HttpCalloutMock.class,
            new SaveSlugMock(
                400,
                '{"success":false,"message":"כתובת הלינק כבר קיימת"}'
            )
        );

        Test.startTest();
        Map<String, Object> result = FormsSetupController.saveSlug(
            'taken-slug'
        );
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        System.assertEquals(
            'כתובת הלינק כבר קיימת',
            result.get('error'),
            'Vercel conflict message should be surfaced to the caller'
        );
        Forms_Config__c cfg = Forms_Config__c.getOrgDefaults();
        System.assertNotEquals(
            'taken-slug',
            cfg.Slug__c,
            'Conflicting slug must not be persisted'
        );
    }

    @isTest
    static void test_saveSlug_server_error_does_not_persist() {
        FormsSetupController.testSiteUrlOverride = TEST_SITE_URL;
        Test.setMock(
            HttpCalloutMock.class,
            new SaveSlugMock(500, '{"error":"internal"}')
        );

        Test.startTest();
        Map<String, Object> result = FormsSetupController.saveSlug('x-slug');
        Test.stopTest();

        System.assertEquals(false, result.get('success'));
        Forms_Config__c cfg = Forms_Config__c.getOrgDefaults();
        System.assertNotEquals(
            'x-slug',
            cfg.Slug__c,
            'Server error must not persist the slug'
        );
    }

    @isTest
    static void test_getSetupStatus_returns_configured_slug() {
        Forms_Config__c seed = new Forms_Config__c(
            SetupOwnerId = UserInfo.getOrganizationId(),
            Slug__c = 'seeded-slug'
        );
        insert seed;

        Test.startTest();
        Map<String, Object> status = FormsSetupController.getSetupStatus();
        Test.stopTest();

        System.assertEquals('seeded-slug', status.get('slug'));
    }
}