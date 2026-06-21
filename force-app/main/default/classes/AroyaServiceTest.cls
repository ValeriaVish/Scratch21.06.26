@isTest
private class AroyaServiceTest {
    private static User stdUser() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        return [
            SELECT Id, Username
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
    }

    @isTest
    static void test_balance_endpoint_success() {
        System.runAs(stdUser()) {
            // Minimal valid BalancePayload JSON
            Map<String, Object> body = new Map<String, Object>{
                'loadId' => 'a0QFAKE000000001AA', // any string is fine for the service layer
                'Zikna' => '10.5',
                'Alman' => '0',
                'Yeled' => '0',
                'Haim' => '0',
                'Mashkanta' => '0',
                'Kosher' => '0',
                'Pensya' => '0',
                'Bituach' => '0',
                'Gemel' => '0',
                'Hishtalmut' => '0',
                'Prat' => '0',
                'Total' => '10.5'
            };
            String jsonPayload = JSON.serialize(body);

            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI = '/services/apexrest/AroyaService/balance';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(jsonPayload);
            RestContext.request = req;
            RestContext.response = res;

            Test.startTest();
            String response = AroyaService.AroyaServiceJSON();
            // Intentionally do NOT call Test.stopTest() to avoid running the Queueable
            Test.stopTest(); // If you prefer to execute the queueable, keep this; otherwise you can remove it.
            // Note: You can safely keep stopTest here if your Queueable runs without strict dependencies.
            // If you encounter failures due to org data, remove this stopTest line.

            System.assertEquals(
                200,
                RestContext.response.statusCode,
                'Should return HTTP 200'
            );
            System.assert(
                response.startsWith('Batch processing started successfully'),
                'Expected enqueue success message for balance'
            );
        }
    }

    @isTest
    static void test_insight_endpoint_success() {
        System.runAs(stdUser()) {
            // Minimal valid InsightPayload JSON
            Map<String, Object> policy1 = new Map<String, Object>{
                'policy_number' => '23446514',
                'recommendation' => new List<String>{ 'שורה 1', 'שורה 2' },
                'saving' => 600
            };
            Map<String, Object> body = new Map<String, Object>{
                'recordId' => '003FAKE000000001AA', // any string is fine at the service layer
                'policies' => new List<Object>{ policy1 },
                'additions' => new List<Object>{
                    new Map<String, Object>{
                        'product_name' => 'קופת גמל להשקעה',
                        'recommendation' => 'רק המלצה',
                        'annualy_fee' => 350
                    }
                }
            };
            String jsonPayload = JSON.serialize(body);

            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI = '/services/apexrest/AroyaService/insight';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(jsonPayload);
            RestContext.request = req;
            RestContext.response = res;

            Test.startTest();
            String response = AroyaService.AroyaServiceJSON();
            // See note in previous test about stopTest()
            Test.stopTest();

            System.assertEquals(
                200,
                RestContext.response.statusCode,
                'Should return HTTP 200'
            );
            System.assert(
                response.startsWith('Batch processing started successfully'),
                'Expected enqueue success message for insight'
            );
        }
    }

    @isTest
    static void test_unknown_endpoint_404() {
        System.runAs(stdUser()) {
            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI = '/services/apexrest/AroyaService/unknown';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf('{"anything":"here"}');
            RestContext.request = req;
            RestContext.response = res;

            Test.startTest();
            String response = AroyaService.AroyaServiceJSON();
            Test.stopTest();

            System.assertEquals(
                404,
                RestContext.response.statusCode,
                'Unknown route should be 404'
            );
            System.assertEquals(
                'נתיב לא מוכר !',
                response,
                'Should return the unknown path message'
            );
        }
    }

    @isTest
    static void test_invalid_json_500() {
        System.runAs(stdUser()) {
            // Hit a real endpoint with invalid JSON to trigger catch -> 500
            RestRequest req = new RestRequest();
            RestResponse res = new RestResponse();
            req.requestURI = '/services/apexrest/AroyaService/insight';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf('INVALID JSON'); // will cause JSON.deserialize to throw
            RestContext.request = req;
            RestContext.response = res;

            Test.startTest();
            String response = AroyaService.AroyaServiceJSON();
            Test.stopTest();

            System.assertEquals(
                500,
                RestContext.response.statusCode,
                'Invalid JSON should be 500'
            );
        }
    }
}