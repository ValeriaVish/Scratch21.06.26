@isTest
private class InsightsServiceTest {
    @isTest
    static void testInsightsServiceJSON_Success() {
        // Step 1: Create test data
        Contact insured = new Contact(FirstName = 'Test', LastName = 'User');
        insert insured;

        Life_Policy__c policy = new Life_Policy__c(
            Name = 'Test Policy',
            Policy_Number__c = '205666027'
        );
        insert policy;

        Load_Identifier__c log = new Load_Identifier__c(
            Name = 'Test Log',
            Insured_Person__c = insured.Id
        );
        insert log;

        // Step 2: Construct payload JSON
        String json = JSON.serialize(
            new Map<String, Object>{
                'loadId' => log.Id,
                'policies' => new List<Object>{
                    new Map<String, Object>{
                        'policy_number' => policy.Policy_Number__c,
                        'recommendation' => new List<String>{
                            'תשואה נמוכה',
                            'דמי ניהול גבוהים'
                        },
                        'saving' => 1200
                    }
                },
                'additions' => new List<Object>{
                    new Map<String, Object>{
                        'product_name' => 'קופת גמל להשקעה',
                        'recommendation' => 'חיסכון גמיש עם יתרונות מס',
                        'annualy_fee' => 400
                    }
                }
            }
        );

        // Step 3: Set up mock request context
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.requestBody = Blob.valueOf(json);
        req.httpMethod = 'POST';
        RestContext.request = req;
        RestContext.response = res;

        // Step 4: Run the REST method
        Test.startTest();
        String result = InsightsService.InsightsServiceJSON();
        Test.stopTest();

        System.assert(
            result.contains('Deprecated!'),
            'Expected success message'
        );
    }

    @isTest
    static void testInsightsServiceJSON_Exception() {
        // Malformed JSON to force JSON.deserializeUntyped() to throw
        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf('{ invalid json'); // deliberately broken
        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();
        String result = InsightsService.InsightsServiceJSON();
        Test.stopTest();

        System.assertEquals('', result, 'Expected empty string on exception');
    }
}