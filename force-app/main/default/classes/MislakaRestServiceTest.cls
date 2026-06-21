@isTest
private class MislakaRestServiceTest {
    @testSetup
    static void setupTestData() {
        UserWithPermissionSet.createSystemAdministartorWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a test account to mock the carrier retrieval
                Account testCarrier = new Account(
                    Name = 'Test Carrier',
                    VAT_Number__c = '123456789'
                );
                insert testCarrier;
                // Create a test Load Identifier
                Load_Identifier__c loadId = new Load_Identifier__c(
                    Name = 'TestLoad',
                    File_Name__c = 'TestFile.csv'
                );
                insert loadId;
            }
        }
    }

    @isTest
    static void testMislakaRestService_Handle9100() {
        // get test user
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            // prepare wrapper
            Load_Identifier__c loadId = [
                SELECT Id
                FROM Load_Identifier__c
                WHERE Name = 'TestLoad'
                LIMIT 1
            ];
            MislakaWrapper wrapper = new MislakaWrapper();
            wrapper.carrierVatId = '123456789';
            wrapper.loadId = loadId.Id;
            wrapper.mislakaNumber = 'MIS001';
            wrapper.productType = '1';

            MislakaWrapper.policy policy = new MislakaWrapper.policy();
            policy.MISPAR_POLISA_O_HESHBON = 'POLICY123';
            wrapper.policies = new List<MislakaWrapper.policy>{ policy };

            String jsonBody = JSON.serialize(wrapper);

            // mock REST request for endpoint /MislakaRestService/9100
            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/MislakaRestService/9100';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(jsonBody);
            RestContext.request = req;

            RestResponse res = new RestResponse();
            RestContext.response = res;

            Test.startTest();
            String response = MislakaRestService.MislakaRestService();
            Test.stopTest();
            System.assert(
                response.contains('9100 started successfully'),
                'Expected success message for 9100'
            );
            System.assertEquals(
                200,
                RestContext.response.statusCode,
                'Should return HTTP 200'
            );

            // Verify staging record was created with correct source
            Policy_Staging__c staging = [
                SELECT Id, Source__c
                FROM Policy_Staging__c
                WHERE Policy_Number__c = 'POLICY123'
                LIMIT 1
            ];
            System.assertEquals(
                'Mislaka',
                staging.Source__c,
                '9100 endpoint should set Source to Mislaka'
            );
        }
    }

    @isTest
    static void testMislakaRestService_Handle2100() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Load_Identifier__c loadId = [
                SELECT Id
                FROM Load_Identifier__c
                WHERE Name = 'TestLoad'
                LIMIT 1
            ];
            MislakaWrapper wrapper = new MislakaWrapper();
            wrapper.carrierVatId = '123456789';
            wrapper.loadId = loadId.Id;
            wrapper.mislakaNumber = 'MIS002';
            wrapper.productType = 'Pension';

            MislakaWrapper.policy policy = new MislakaWrapper.policy();
            policy.MISPAR_POLISA_O_HESHBON = 'POLICY2100';
            wrapper.policies = new List<MislakaWrapper.policy>{ policy };

            String jsonBody = JSON.serialize(wrapper);

            // mock REST request for /MislakaRestService/2100
            RestRequest req = new RestRequest();
            req.requestUri = '/services/apexrest/MislakaRestService/2100';
            req.httpMethod = 'POST';
            req.requestBody = Blob.valueOf(jsonBody);
            RestContext.request = req;

            RestResponse res = new RestResponse();
            RestContext.response = res;

            Test.startTest();
            String response = MislakaRestService.MislakaRestService();
            Test.stopTest();
            System.assert(
                response.contains('2100 started successfully'),
                'Expected success message for 2100'
            );
            System.assertEquals(
                200,
                RestContext.response.statusCode,
                'Should return HTTP 200'
            );

            // Verify staging record was created with correct source
            Policy_Staging__c staging = [
                SELECT Id, Source__c
                FROM Policy_Staging__c
                WHERE Policy_Number__c = 'POLICY2100'
                LIMIT 1
            ];
            System.assertEquals(
                'Mislaka_2100',
                staging.Source__c,
                '2100 endpoint should set Source to Mislaka_2100'
            );
        }
    }

    @isTest
    static void testMislakaRestService_Failure() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Mock a faulty request body
                RestRequest req = new RestRequest();
                req.requestBody = Blob.valueOf('Invalid JSON');
                RestContext.request = req;
                RestContext.response = new RestResponse();

                Test.startTest();
                String response = MislakaRestService.MislakaRestService();
                Test.stopTest();

                // Assertions
                System.assert(
                    response.contains('Error'),
                    'Response should contain an error message'
                );
                System.assertEquals(
                    500,
                    RestContext.response.statusCode,
                    'Expected status code 500 for error'
                );
            }
        }
    }
}