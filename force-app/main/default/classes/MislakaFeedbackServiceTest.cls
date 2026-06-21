@isTest
public class MislakaFeedbackServiceTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testProcessFeedback() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create a mock payload list
                List<MislakaFeedbackWrapper.MislakaFeedbackPayload> payloadList = new List<MislakaFeedbackWrapper.MislakaFeedbackPayload>();
                payloadList.add(
                    new MislakaFeedbackWrapper.MislakaFeedbackPayload()
                );

                // Invoke the processFeedback method
                String result = MislakaFeedbackService.processFeedback(
                    payloadList
                );

                // Assert the expected result
                System.assertEquals(
                    'Successfully received data and queued for processing.',
                    result
                );
            }
        }
    }

    @isTest
    static void testProcessFeedbackWithException() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];

            System.runAs(user) {
                // Pass null to simulate an exception
                String result = MislakaFeedbackService.processFeedback(null);

                // Assert that the returned message starts with 'Error: '
                System.assert(
                    result.startsWith('Error: '),
                    'Expected an error message but got: ' + result
                );
            }
        }
    }
}