@isTest
public class HBServiceTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testHBServiceJSON() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock HTTP callout
                MockHttpCallout mock = new MockHttpCallout();
                mock.success = true;
                Test.setMock(HttpCalloutMock.class, mock);

                // Create a test Load_Identifier__c record
                Load_Identifier__c testLog = new Load_Identifier__c(
                    Name = 'Test Log',
                    File_Name__c = 'TestFile.csv',
                    Mislaka_Number__c = '12345'
                );
                insert testLog;

                // Create a payload for the request
                String payload = JSON.serialize(
                    new Map<String, Object>{
                        'logRecordId' => testLog.Id,
                        'recordId' => '001FakeRecordId123',
                        'policies' => new List<Map<String, Object>>{
                            new Map<String, Object>{
                                'policyNumber' => 'Policy123',
                                'policyStatus' => 'Active'
                            }
                        }
                    }
                );

                // Mock the HTTP request
                RestRequest req = new RestRequest();
                RestResponse res = new RestResponse();
                req.requestUri = '/services/apexrest/HBService';
                req.httpMethod = 'POST';
                req.requestBody = Blob.valueOf(payload);
                RestContext.request = req;
                RestContext.response = res;

                // Call the method and capture the response
                String result = HBService.HBServiceJSON();

                // Assert the response
                System.assertNotEquals(
                    null,
                    result,
                    'Expected a non-null response'
                );
                System.assert(
                    result.contains('Batch processing started successfully'),
                    'Expected batch process to start'
                );
            }
        }
    }

    @isTest
    static void testHBServiceJSONInvalidLogId() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock HTTP callout
                MockHttpCallout mock = new MockHttpCallout();
                mock.success = true;
                Test.setMock(HttpCalloutMock.class, mock);

                // Create a payload with a non-existent log ID
                String payload = JSON.serialize(
                    new Map<String, Object>{
                        'logRecordId' => 'NonExistentLogId',
                        'recordId' => '001FakeRecordId123',
                        'policies' => new List<Map<String, Object>>{
                            new Map<String, Object>{
                                'policyNumber' => 'Policy123',
                                'policyStatus' => 'Active'
                            }
                        }
                    }
                );

                // Mock the HTTP request
                RestRequest req = new RestRequest();
                RestResponse res = new RestResponse();
                req.requestUri = '/services/apexrest/HBService';
                req.httpMethod = 'POST';
                req.requestBody = Blob.valueOf(payload);
                RestContext.request = req;
                RestContext.response = res;

                // Call the method and capture the response
                String result = HBService.HBServiceJSON();

                // Assert the response
                System.assertEquals(
                    'log id not found!.',
                    result,
                    'Expected response to indicate log ID not found'
                );
            }
        }
    }

    @isTest
    static void testHBServiceJSONExceptionHandling() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock HTTP callout
                MockHttpCallout mock = new MockHttpCallout();
                mock.fail = true;
                Test.setMock(HttpCalloutMock.class, mock);

                // Create an invalid payload
                String invalidPayload = '{ "invalidField": "InvalidValue" }';

                // Mock the HTTP request
                RestRequest req = new RestRequest();
                RestResponse res = new RestResponse();
                req.requestUri = '/services/apexrest/HBService';
                req.httpMethod = 'POST';
                req.requestBody = Blob.valueOf(invalidPayload);
                RestContext.request = req;
                RestContext.response = res;

                // Call the method and capture the response
                String result = HBService.HBServiceJSON();

                System.Debug(result);

                // Assert the response
                System.assert(
                    result.contains('log id'),
                    'Expected an error message in the response'
                );
            }
        }
    }
}