@isTest
public class ElementaryCalculatorControllerTest {
    @testSetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testCarNumberDetails_Success() {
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
                MockHttpCallout mock = new MockHttpCallout();
                mock.success = true;
                Test.setMock(HttpCalloutMock.class, mock);

                Map<String, Object> payload = new Map<String, Object>{
                    'carNumber' => '123456'
                };
                Map<String, Object> result = ElementaryCalculatorController.carNumberDetails(
                    payload
                );

                System.assertNotEquals(
                    null,
                    result,
                    'Result should not be null'
                );
                System.assert(
                    mock.lastRequestBody.contains('123456'),
                    'Request body should contain car number'
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testSubmitCalculateJob_202Accepted() {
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
                MockHttpCallout mock = new MockHttpCallout();
                mock.success = true;
                Test.setMock(HttpCalloutMock.class, mock);

                Map<String, Object> formData = new Map<String, Object>{
                    'field1' => 'value1'
                };
                Map<String, Object> response = ElementaryCalculatorController.submitCalculateJob(
                    formData,
                    'USER1'
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testPollCalculateJob_Done() {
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
                MockHttpCallout mock = new MockHttpCallout();
                mock.success = true;
                Test.setMock(HttpCalloutMock.class, mock);

                Map<String, Object> response = ElementaryCalculatorController.pollCalculateJob(
                    'JOB123'
                );
                Test.stopTest();
            }
        }
    }
}