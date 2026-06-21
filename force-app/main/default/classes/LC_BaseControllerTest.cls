@IsTest
private class LC_BaseControllerTest {
    // === Dummy ILC implementation ===
    private class DummyILC implements ILCController {
        public Response executeAction(Map<String, Object> params) {
            return new Response('ILC executed', true);
        }
    }

    // === Dummy Kavkom implementation ===
    private class DummyKavkom implements kavkom_ILCController {
        public Response executeAction(
            String actionName,
            Map<String, Object> params
        ) {
            return new Response('Kavkom executed: ' + actionName, true);
        }
    }

    @isTest
    static void responseTest() {
        Response res = new Response('test');
        res = new Response('test', true);
        res = new Response(true, 'test');
        res = new Response();
        try {
            Integer i = 5 / 0;
        } catch (Exception e) {
            res = new Response(e);
        }
        System.assertNotEquals(null, res);
    }

    @isTest
    static void constructorTest() {
        Account a = new Account(Name = 'test');
        insert a;
        ApexPages.StandardController sc = new ApexPages.StandardController(a);
        LC_BaseController c = new LC_BaseController(sc);
        System.assertNotEquals(null, c);
    }

    @isTest
    static void executeJsTest() {
        String result = LC_BaseController.executeJsButton(
            'LC_ContactPoliciesController',
            JSON.serialize(new Map<String, Object>{ 'key' => 'val' })
        );
        System.debug('executeJsTest result: ' + result);
        System.assertNotEquals(null, result);
    }

    @isTest
    static void executeVFTest() {
        Response resp = LC_BaseController.executeVF(
            'LC_BaseControllerTest.DummyILC',
            new Map<String, Object>()
        );
        System.debug('executeVFTest resp: ' + resp);
        System.assertNotEquals(null, resp);
    }

    @isTest
    static void executeILControllerTest() {
        Response resp = LC_BaseController.execute(
            'LC_BaseControllerTest.DummyILC',
            new Map<String, Object>{ 'param1' => 'x' }
        );
        System.debug('executeILControllerTest resp: ' + resp);
        System.assertNotEquals(null, resp);
    }

    @isTest
    static void executeKavkomILControllerTest() {
        Response resp = LC_BaseController.execute(
            'LCCallDetailsController',
            new Map<String, Object>{
                LC_BaseController.ACTION_NAME => 'doSomething'
            }
        );
        System.debug('executeKavkomILControllerTest resp: ' + resp);
        System.assertNotEquals(null, resp);
    }

    @isTest
    static void executeInvalidTypeTest() {
        Response resp = LC_BaseController.execute(
            'Account', // exists but doesn’t implement the interfaces
            new Map<String, Object>()
        );
        System.debug('executeInvalidTypeTest resp: ' + resp);
        System.assertNotEquals(null, resp);
    }

    @isTest
    static void executeNotFoundTypeTest() {
        Response resp = LC_BaseController.execute(
            'DefinitelyNotAClass', // doesn’t exist
            new Map<String, Object>()
        );
        System.debug('executeNotFoundTypeTest resp: ' + resp);
        System.assertNotEquals(null, resp);
    }

    @isTest
    static void emptyConstructorTest() {
        LC_BaseController c = new LC_BaseController();
        System.assertNotEquals(null, c);
    }
}