@isTest
public class FeedbackServiceTest {
    @testSetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    public static void testProcessFeedback() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (users.isEmpty()) {
            System.assert(false, 'Test user not found');
        }

        System.runAs(users[0]) {
            // Step 1: Create test data for MislakaFeedbackPayload
            FeedbackWrapper.MislakaFeedbackPayload testPayload = new FeedbackWrapper.MislakaFeedbackPayload();
            testPayload.loadKey = 'testLoadKey';
            testPayload.feedbackData = new FeedbackWrapper.MislakaFeedback();
            testPayload.feedbackData.MISPAR_MEZAHE_PONE = '123456789';

            // Step 2: Insert mock Account and Load_Identifier__c
            Account mockCarrier = new Account(
                Name = 'Test Carrier',
                ProFin__Vat_Number__c = '123456789'
            );
            insert mockCarrier;

            Load_Identifier__c mockLog = new Load_Identifier__c(
                Name = 'Test Log',
                Mislaka_Number__c = 'testLoadKey'
            );
            insert mockLog;

            // Step 4: Mock request body
            RestRequest req = new RestRequest();
            req.requestBody = Blob.valueOf(JSON.serialize(testPayload));
            RestContext.request = req;

            Test.startTest();
            String response = FeedbackService.processFeedback();
            Test.stopTest();

            // Step 5: Validate response
            System.assertEquals(
                'Successfully received data and queued for processing.',
                response
            );

            // Step 6: Validate job enqueued
            Integer jobCount = [
                SELECT COUNT()
                FROM AsyncApexJob
                WHERE JobType = 'Queueable'
            ];
            System.assertEquals(
                1,
                jobCount,
                'Queueable job should be enqueued'
            );
        }
    }

    @isTest
    public static void testProcessFeedback_ExceptionHandling() {
        Test.startTest();
        RestRequest req = new RestRequest();
        req.requestBody = Blob.valueOf('{ invalid json }'); // Simulate bad request
        RestContext.request = req;

        String response = FeedbackService.processFeedback();
        Test.stopTest();

        System.assert(
            response.startsWith('Error:'),
            'Exception message should be returned'
        );
    }
}