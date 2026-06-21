@IsTest
private class PoliciesBatchProcessorServiceTest {
    // --- Shared test setup: create a runnable user, carrier by VAT, and a Load Identifier ---
    @testSetup
    static void setupData() {
        UserWithPermissionSet.createSystemAdministartorWithAssignedPermissionSet();
        System.runAs(getStdUser()) {
            // Create Insurance Carrier (queried later by VAT in ProFin.ProdukziaWrapper.getCarrierId)
            Account carrier = new Account(
                Name = 'Test Carrier',
                VAT_Number__c = '211566'
            );
            insert carrier;

            // Create Load Identifier (RecordType optional)
            Load_Identifier__c loadId = new Load_Identifier__c(
                Name = 'logTest'
            );
            try {
                Map<String, Schema.RecordTypeInfo> rtMap = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName();
                if (rtMap != null && rtMap.containsKey('Prat')) {
                    loadId.RecordTypeId = rtMap.get('Prat').getRecordTypeId();
                }
            } catch (Exception e) {
                /* ignore if RT not present in org */
            }
            insert loadId;
        }
    }

    // Helper to fetch the standard test user
    private static User getStdUser() {
        return [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
    }

    // =========================
    // XML endpoint happy-path
    // =========================
    @IsTest
    static void test_handleXml_success() {
        System.runAs(getStdUser()) {
            Id loadId = [
                SELECT Id
                FROM Load_Identifier__c
                WHERE Name = 'logTest'
                LIMIT 1
            ]
            .Id;

            List<Object> payload = new List<Object>();
            for (Integer i = 1; i <= 3; i++) {
                Map<String, Object> p = new Map<String, Object>{
                    'MISPAR_POLISA_O_HESHBON' => 'XML' + String.valueOf(i)
                };
                payload.add(p);
            }

            Map<String, Object> body = new Map<String, Object>{
                'loadIdentifierId' => (String) loadId,
                'carrierId' => '211566',
                'payloadData' => payload
            };
            String jsonBody = JSON.serialize(body);

            // Mock REST context to the correct routed endpoint
            RestRequest req = new RestRequest();
            req.requestURI = '/services/apexrest/PoliciesProcessJSON/xml';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(jsonBody);
            RestContext.request = req;
            RestContext.response = new RestResponse();

            Test.startTest();
            String result = PoliciesBatchProcessorService.processJSON();
            Test.stopTest();

            System.assertEquals(
                200,
                RestContext.response.statusCode,
                'XML path should return 200'
            );
            System.assert(
                result.startsWith('Batch processing started successfully.'),
                'Should return batch start message'
            );
        }
    }

    // =========================
    // main endpoint happy-path
    // =========================
    @IsTest
    static void test_handleMain_success() {
        System.runAs(getStdUser()) {
            Id loadId = [
                SELECT Id
                FROM Load_Identifier__c
                WHERE Name = 'logTest'
                LIMIT 1
            ]
            .Id;

            // Build ProdukziaWrapper.PoliciesRequest body for /main
            ProdukziaWrapper.PoliciesRequest reqWrap = new ProdukziaWrapper.PoliciesRequest();
            reqWrap.loadIdentifierId = (String) loadId;
            reqWrap.carrierId = '211566';
            reqWrap.payloadData = new List<ProdukziaWrapper.PolicyPayload>();

            for (Integer i = 1; i <= 3; i++) {
                ProdukziaWrapper.PolicyPayload p = new ProdukziaWrapper.PolicyPayload();
                p.SHEM_TOCHNIT = 'policy' + i;
                p.MISPAR_POLISA_O_HESHBON = 'MAIN' + i;
                reqWrap.payloadData.add(p);
            }

            String jsonBody = JSON.serialize(reqWrap);

            RestRequest req = new RestRequest();
            req.requestURI = '/services/apexrest/PoliciesProcessJSON/main';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(jsonBody);
            RestContext.request = req;
            RestContext.response = new RestResponse();

            Test.startTest();
            String result = PoliciesBatchProcessorService.processJSON();
            Test.stopTest();

            System.assertEquals(
                200,
                RestContext.response.statusCode,
                'main path should return 200'
            );
            System.assert(
                result.startsWith('Batch processing started successfully.'),
                'Should return batch start message'
            );
        }
    }

    // =========================
    // Unknown endpoint => 404
    // =========================
    @IsTest
    static void test_unknown_path_404() {
        System.runAs(getStdUser()) {
            RestRequest req = new RestRequest();
            req.requestURI = '/services/apexrest/PoliciesProcessJSON/not-exist';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf('{}');
            RestContext.request = req;
            RestContext.response = new RestResponse();

            Test.startTest();
            String result = PoliciesBatchProcessorService.processJSON();
            Test.stopTest();

            System.assertEquals(
                404,
                RestContext.response.statusCode,
                'Unknown path should be 404'
            );
            System.assertEquals(
                'נתיב לא מוכר !',
                result,
                'Should return unknown path message'
            );
        }
    }

    // =========================
    // Malformed JSON => 500
    // =========================
    @IsTest
    static void test_error_500_invalid_json() {
        System.runAs(getStdUser()) {
            RestRequest req = new RestRequest();
            // No endpoint suffix -> still goes through router, but we want it to hit an endpoint and fail on parse.
            req.requestURI = '/services/apexrest/PoliciesProcessJSON/main';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(
                '{"thisIs":"not matching the expected model",'
            ); // malformed JSON
            RestContext.request = req;
            RestContext.response = new RestResponse();

            Test.startTest();
            String result = PoliciesBatchProcessorService.processJSON();
            Test.stopTest();

            System.assertEquals(
                500,
                RestContext.response.statusCode,
                'Invalid JSON should yield 500'
            );
            System.assert(
                result.startsWith('Error:'),
                'Response should begin with Error:'
            );
        }
    }
}