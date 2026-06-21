@isTest
public class MislakaFeedbackWrapperTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testMislakaFeedbackPayload() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create an instance of MislakaFeedbackPayload
                MislakaFeedbackWrapper.MislakaFeedbackPayload feedbackPayload = new MislakaFeedbackWrapper.MislakaFeedbackPayload();

                // Set test values
                feedbackPayload.Mislaka_Number = '123456789';
                feedbackPayload.Feedback_Level = '1';
                feedbackPayload.Feedback_Type = '2';
                feedbackPayload.Feedback_Report_Type = '3';
                feedbackPayload.Feedback_Record_Status = '4';
                feedbackPayload.Feedback_file_level_error = '5';
                feedbackPayload.Feedback_Record_Level_Error = '6';
                feedbackPayload.Feedback_Record_Level_Response = '7';
                feedbackPayload.Error = 'Sample error message';
                feedbackPayload.Load_Identifier_Lookup = '001D000000IRt53';
                feedbackPayload.carrier_vat_id = '12345678901234';

                // Validate the values are set correctly
                System.assertEquals(
                    '123456789',
                    feedbackPayload.Mislaka_Number,
                    'Mislaka_Number did not match'
                );
                System.assertEquals(
                    '1',
                    feedbackPayload.Feedback_Level,
                    'Feedback_Level did not match'
                );
                System.assertEquals(
                    '2',
                    feedbackPayload.Feedback_Type,
                    'Feedback_Type did not match'
                );
                System.assertEquals(
                    '3',
                    feedbackPayload.Feedback_Report_Type,
                    'Feedback_Report_Type did not match'
                );
                System.assertEquals(
                    '4',
                    feedbackPayload.Feedback_Record_Status,
                    'Feedback_Record_Status did not match'
                );
                System.assertEquals(
                    '5',
                    feedbackPayload.Feedback_file_level_error,
                    'Feedback_file_level_error did not match'
                );
                System.assertEquals(
                    '6',
                    feedbackPayload.Feedback_Record_Level_Error,
                    'Feedback_Record_Level_Error did not match'
                );
                System.assertEquals(
                    '7',
                    feedbackPayload.Feedback_Record_Level_Response,
                    'Feedback_Record_Level_Response did not match'
                );
                System.assertEquals(
                    'Sample error message',
                    feedbackPayload.Error,
                    'Error did not match'
                );
                System.assertEquals(
                    '001D000000IRt53',
                    feedbackPayload.Load_Identifier_Lookup,
                    'Load_Identifier_Lookup did not match'
                );
                System.assertEquals(
                    '12345678901234',
                    feedbackPayload.carrier_vat_id,
                    'carrier_vat_id did not match'
                );
            }
        }
    }
}