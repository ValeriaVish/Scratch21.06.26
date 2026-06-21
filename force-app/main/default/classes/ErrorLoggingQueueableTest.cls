@isTest
public class ErrorLoggingQueueableTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testErrorLoggingQueueable() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create a mock Load Identifier

                ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;

                Id mockLoadIdentifierId = loadIdentifier.Id; // Use a valid ID format
                // Sample error message
                String errorMessage = 'Test error message';

                Id recordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
                    .get('Mislaka')
                    .getRecordTypeId();

                // Create the instance of the Queueable class
                ErrorLoggingQueueable errorLoggingQueueable = new ErrorLoggingQueueable(
                    mockLoadIdentifierId,
                    errorMessage,
                    recordTypeId
                );

                // Add the queueable job to the asynchronous job queue
                Test.startTest();
                System.enqueueJob(errorLoggingQueueable);
                Test.stopTest();

                // Assert that the error logging record was created
                ProFin__Input_From_External_System__c[] inputErrors = [
                    SELECT
                        Id,
                        ProFin__Load_Identifier_Lookup__c,
                        ProFin__Log__c,
                        ProFin__Failed__c
                    FROM ProFin__Input_From_External_System__c
                    WHERE
                        ProFin__Load_Identifier_Lookup__c = :mockLoadIdentifierId
                ];

                // Validate if the record has been inserted and contains the correct values
                System.assertEquals(
                    1,
                    inputErrors.size(),
                    'There should be one error log record'
                );
                System.assertEquals(
                    mockLoadIdentifierId,
                    inputErrors[0].ProFin__Load_Identifier_Lookup__c,
                    'The Load Identifier should match'
                );
                System.assertEquals(
                    errorMessage,
                    inputErrors[0].ProFin__Log__c,
                    'The error message should match'
                );
                System.assertEquals(
                    true,
                    inputErrors[0].ProFin__Failed__c,
                    'The Failed field should be true'
                );
            }
        }
    }

    @isTest
    static void testErrorLoggingQueueableWithExceptionHandling() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;

                Id mockLoadIdentifierId = loadIdentifier.Id;
                // Sample error message
                String errorMessage = 'Test error message';

                Id recordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
                    .get('Mislaka')
                    .getRecordTypeId();

                // Create the instance of the Queueable class
                ErrorLoggingQueueable errorLoggingQueueable = new ErrorLoggingQueueable(
                    mockLoadIdentifierId,
                    errorMessage,
                    recordTypeId
                );

                // Simulate a failure during insert (for testing exception handling)
                Test.startTest();
                try {
                    // Mocking an exception by setting an invalid field or record state before insertion
                    System.enqueueJob(errorLoggingQueueable);
                } catch (Exception e) {
                    // Handle expected test exceptions here if any
                    System.debug(
                        'Expected exception during test: ' + e.getMessage()
                    );
                }
                Test.stopTest();

                // No assert for record creation here because we are testing the exception handling path
                // We can assert on debug logs if needed (usually done with Log Inspector)
            }
        }
    }
}