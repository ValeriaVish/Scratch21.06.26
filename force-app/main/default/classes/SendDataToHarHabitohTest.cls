@isTest
public class SendDataToHarHabitohTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    // Mock class for HTTP response
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();

            // Simulate a successful response with status code 200 and a success message
            res.setStatusCode(200);
            res.setBody('{"status": "success"}'); // Simulating a successful API response
            return res;
        }
    }

    @isTest
    static void testSendDataToHarHabitoh() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock response for the callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Create test records
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    Name = 'Test Finance Consult'
                    //Har_Habitoh_Status__c = 'New'
                );
                insert financeConsult;

                user.Agency_Vat_Number__c = '123456789';
                update user;

                // Now call the method with a valid recordId
                String recordId = financeConsult.Id;

                Test.startTest();
                SendDataToHarHabitoh.sendDataToHarHabitoh(recordId);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testSendDataToHarHabitohContact() {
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

                NotificationPublisher pub = new NotificationPublisher(
                    'BatchNotification'
                );

                // Set up the mock response for the callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                Contact contact = new Contact(
                    FirstName = 'John',
                    LastName = 'Doe'
                );
                insert contact;
                user.Agency_Vat_Number__c = '123456789';
                update user;

                // Now call the method with a valid recordId
                String recordId = contact.Id;

                Test.startTest();
                SendDataToHarHabitoh.sendDataToHarHabitoh(recordId);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testQueueableExecution() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock response for the callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Create test records
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    Name = 'Test Finance Consult'
                    // Har_Habitoh_Status__c = 'New'
                );
                insert financeConsult;

                // Create a mock Load Identifier and Notification Publisher
                ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;

                NotificationPublisher pub = new NotificationPublisher(
                    'BatchNotification'
                );

                user.Agency_Vat_Number__c = '123456789';
                update user;

                // Start the queueable job
                HarHabitohCalloutQueueable queueable = new HarHabitohCalloutQueueable(
                    financeConsult.Id,
                    loadIdentifier,
                    '123456789',
                    pub
                );
                Test.startTest();
                System.enqueueJob(queueable);
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testQueueableExecutionContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Set up the mock response for the callout
                Test.setMock(
                    HttpCalloutMock.class,
                    new MockHttpResponseGenerator()
                );

                // Create test records

                Contact contact = new Contact(
                    FirstName = 'John',
                    LastName = 'Doe'
                    // Har_Habitoh_Data_Status__c = 'New'
                );
                insert contact;

                // Create a mock Load Identifier and Notification Publisher
                ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;

                NotificationPublisher pub = new NotificationPublisher(
                    'BatchNotification'
                );

                user.Agency_Vat_Number__c = '123456789';
                update user;
                // Start the queueable job
                HarHabitohCalloutQueueable queueable = new HarHabitohCalloutQueueable(
                    contact.Id,
                    loadIdentifier,
                    '123456789',
                    pub
                );
                Test.startTest();
                System.enqueueJob(queueable);
                Test.stopTest();
            }
        }
    }
}