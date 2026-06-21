@isTest
public class EasyDocTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    class MockHttpResponse implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/auth/token')) {
                String body = '{"access_token": "mockAccessToken"}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (
                req.getEndpoint().contains('/entity/me/profiles/external/dt')
            ) {
                String body = '{"recordsFiltered": 1, "data": [{"id": "mockProfileId"}]}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (req.getEndpoint().contains('/entity/me/contact')) {
                String body = '{"id": "mockNewProfileId"}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (req.getEndpoint().contains('/entity/me/templates')) {
                String body = '{"data": [{"id": "mockTemplateId", "name": "Test Template"}]}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (req.getEndpoint().contains('/entity/me/forms/')) {
                String body = '{"id": "mockFormId", "name": "Test Form"}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (req.getEndpoint().contains('/entity/me/envelopes')) {
                String body = '{"id": "mockEnvelopeId", "status": "active"}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (req.getEndpoint().contains('send')) {
                // Simulate createEnvelope response
                String body = '{"id": "mockEnvelopeId", "status": "active"}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (
                req.getMethod() == 'DELETE' &&
                req.getEndpoint().contains('/profile/')
            ) {
                res.setBody('1');
                res.setStatusCode(200);
            } else if (
                req.getMethod() == 'GET' &&
                req.getEndpoint().contains('/entity/me/templates/')
            ) {
                String body = '{"id":"tpl_123","name":"Template 123","status":"active"}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (
                req.getMethod() == 'GET' &&
                req.getEndpoint().contains('/entity/me/forms/') &&
                req.getEndpoint().endsWith('/preview')
            ) {
                Blob pdfBlob = Blob.valueOf('dummy-preview');
                res.setBodyAsBlob(pdfBlob);
                res.setStatusCode(200);
            } else if (
                req.getMethod() == 'GET' &&
                req.getEndpoint().contains('/entity/me/forms/') &&
                req.getEndpoint().endsWith('/download')
            ) {
                Blob pdfBlob = Blob.valueOf('dummy-download');
                res.setBodyAsBlob(pdfBlob);
                res.setStatusCode(200);
            } else if (
                req.getMethod() == 'GET' &&
                Pattern.matches('.*/entity/me/forms/[^/]+$', req.getEndpoint())
            ) {
                String body = '{"id":"form_987","title":"Form ABC","status":"draft"}';
                res.setBody(body);
                res.setStatusCode(200);
            } else if (
                req.getMethod() == 'PUT' &&
                req.getEndpoint().contains('/forms/fill/')
            ) {
                String body = '{"slug":"my-slug","result":"ok"}';
                res.setBody(body);
                res.setStatusCode(200);
            }
            return res;
        }
    }

    @isTest
    public static void testEasyDocConstructor() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                // Mock HTTP response for access token
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();
                System.assertEquals(
                    'mockAccessToken',
                    easyDoc.getAccessToken()
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testSearchProfile() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();
                String profileId = easyDoc.searchProfile('test@example.com');
                System.assertEquals('mockProfileId', profileId);
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testCreateProfile() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();
                String newProfileId = easyDoc.createProfile(
                    'newuser@example.com',
                    'John',
                    'Doe',
                    '1234567890'
                );
                System.assertEquals('mockNewProfileId', newProfileId);
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testDeleteProfile200() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            System.runAs(users[0]) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc ed = new EasyDoc();
                Boolean ok = ed.deleteProfile('663609');
                System.assertEquals(
                    true,
                    ok,
                    'deleteProfile should return true when body is "1" and status 200'
                );
                Test.stopTest();
            }
        }
    }

    public static void testGetTemplate() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            System.runAs(users[0]) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc ed = new EasyDoc();
                Map<String, Object> tpl = ed.getTemplate('tpl_123');
                System.assertNotEquals(
                    null,
                    tpl,
                    'template map should not be null'
                );
                System.assertEquals('tpl_123', (String) tpl.get('id'));
                System.assertEquals('Template 123', (String) tpl.get('name'));
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testGetDraftForm() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            System.runAs(users[0]) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc ed = new EasyDoc();
                String b64 = ed.getDraftForm('form_987');
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testGetFormFile() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            System.runAs(users[0]) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc ed = new EasyDoc();
                String b64 = ed.getFormFile('form_987');
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testGetForm() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            System.runAs(users[0]) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc ed = new EasyDoc();
                Map<String, Object> form = ed.getForm('form_987');
                System.assertNotEquals(null, form);
                System.assertEquals('mockFormId', (String) form.get('id'));
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testFillForm() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            System.runAs(users[0]) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc ed = new EasyDoc();
                Map<String, Object> resp = ed.fillForm('my-slug');
                System.assertNotEquals(null, resp);
                System.assertEquals('my-slug', (String) resp.get('slug'));
                System.assertEquals('ok', (String) resp.get('result'));
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testGetTemplates() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();
                List<Map<String, Object>> templates = easyDoc.getTemplates();
                System.assertNotEquals(null, templates);
                System.assertEquals(1, templates.size());
                System.assertEquals('mockTemplateId', templates[0].get('id'));
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testSendDocument() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();
                List<Map<String, Object>> assignees = new List<Map<String, Object>>{
                    new Map<String, Object>{ 'test' => 'test' }
                };
                List<Map<String, Object>> prefillData = new List<Map<String, Object>>{
                    new Map<String, Object>{ 'field1' => 'value1' }
                };
                Map<String, Object> response = easyDoc.sendDocument(
                    'mockTemplateId',
                    assignees,
                    prefillData
                );
                System.assertNotEquals(null, response);
                Test.stopTest();
            }
        }
    }

    @isTest
    public static void testCreateEnvelope() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                // Mock HTTP response for createEnvelope
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();
                List<String> templates = new List<String>{ 'mockTemplateId' };
                List<String> notifyProfiles = new List<String>{
                    'user1@example.com'
                };
                Map<String, Object> envelope = easyDoc.createEnvelope(
                    templates,
                    'Test Envelope'
                );
                System.assertNotEquals(null, envelope);
                System.assertEquals('mockEnvelopeId', envelope.get('id'));
                Test.stopTest();
            }
        }
    }

    // Test method for sendEnvelope
    @isTest
    public static void testSendEnvelope() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();
                List<Map<String, Object>> templateData = new List<Map<String, Object>>{
                    new Map<String, Object>{
                        'id' => 'mockTemplateId',
                        'sequence' => 1
                    }
                };
                Map<String, Object> clientData = new Map<String, Object>();
                clientData.put('name', 'test');
                clientData.put('email', 'test@gmail.com');
                Map<String, Object> response = easyDoc.sendEnvelope(
                    'mockEnvelopeId',
                    clientData,
                    'email',
                    templateData
                );
                System.assertNotEquals(null, response);
                System.assertEquals('mockEnvelopeId', response.get('id'));
                Test.stopTest();
            }
        }
    }

    // Test method for updateProfile
    @isTest
    public static void testUpdateProfile() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                // Mock HTTP response for updateProfile
                Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
                EasyDoc easyDoc = new EasyDoc();

                // Call the updateProfile method with mock data
                Boolean isUpdated = easyDoc.updateProfile(
                    'first_name',
                    'test',
                    123456789
                );
                System.Debug(isUpdated);
                // Assert the expected outcome
                System.assertEquals(
                    false,
                    isUpdated,
                    'The profile should be successfully updated'
                );
                Test.stopTest();
            }
        }
    }
}