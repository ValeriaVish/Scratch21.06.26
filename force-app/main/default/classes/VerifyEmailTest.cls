@isTest
public class VerifyEmailTest {
    @testSetup
    static void setupTestData() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testHandleInboundEmail_WithVerificationUrl() {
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

                // Prepare the test email
                Messaging.InboundEmail email = new Messaging.InboundEmail();
                email.plainTextBody = 'Please verify your email using this link: https://example.com/verify?code=12345';
                Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();
                envelope.fromAddress = 'sender@example.com';

                // Instantiate and call the handler
                VerifyEmail handler = new VerifyEmail();
                Messaging.InboundEmailResult result = handler.handleInboundEmail(
                    email,
                    envelope
                );

                // Assert that a verification record was created
                Email_Verification__c[] verifications = [
                    SELECT Id, Email__c, Verification_URL__c
                    FROM Email_Verification__c
                ];
                System.assertEquals(
                    1,
                    verifications.size(),
                    'One verification record should be created.'
                );
                System.assertEquals(
                    'sender@example.com',
                    verifications[0].Email__c,
                    'Email should match sender email.'
                );
                System.assertEquals(
                    'https://example.com/verify?code=12345',
                    verifications[0].Verification_URL__c,
                    'URL should match the extracted verification link.'
                );

                Test.stopTest();
            }
        }
    }

    @isTest
    static void testHandleInboundEmail_WithoutVerificationUrl() {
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

                // Prepare the test email without a URL
                Messaging.InboundEmail email = new Messaging.InboundEmail();
                email.plainTextBody = 'Hello, please verify your email.';
                Messaging.InboundEnvelope envelope = new Messaging.InboundEnvelope();
                envelope.fromAddress = 'sender@example.com';

                // Instantiate and call the handler
                VerifyEmail handler = new VerifyEmail();
                Messaging.InboundEmailResult result = handler.handleInboundEmail(
                    email,
                    envelope
                );

                // Assert that no verification record was created
                Email_Verification__c[] verifications = [
                    SELECT Id
                    FROM Email_Verification__c
                ];
                System.assertEquals(
                    0,
                    verifications.size(),
                    'No verification record should be created when there is no URL.'
                );

                Test.stopTest();
            }
        }
    }
}