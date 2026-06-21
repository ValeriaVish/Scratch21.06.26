@isTest
public class HarHabituchServiceTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testProcessHarHabituchSuccess() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Setup test data
                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Har_Habituch')
                    .getRecordTypeId();

                Load_Identifier__c testLog = new Load_Identifier__c(
                    Name = 'Test Log',
                    RecordTypeId = logRecordTypeId
                );
                insert testLog;

                HarHabituchWrapper.HarHabituchPayload testPayload = new HarHabituchWrapper.HarHabituchPayload();
                testPayload.recordId = '001XXXXXXXXXXXXXXX';
                testPayload.logRecordId = testLog.Id;

                HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
                policy.POLICY_NUMBER = 'POL12345';
                policy.MAIN_BRANCH = 'Health';
                policy.PRODUCT_TYPE = 'Life Insurance';
                policy.ACTIVE = 'Yes';
                policy.TAG = 'Premium';
                policy.COMPANY = 'ABC Insurance';

                HarHabituchWrapper.Covers cover = new HarHabituchWrapper.Covers();
                cover.SECONDARY_BRANCH = 'Dental';
                cover.START_DATE = '2025-01-01';
                cover.END_DATE = '2030-01-01';
                cover.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover.PREMIUME_TYPE = 'Annual';
                cover.PLAN_CLASTIFIED = 'Standard';

                policy.covers = new List<HarHabituchWrapper.Covers>{ cover };
                testPayload.policies = new List<HarHabituchWrapper.PolicyPayload>{
                    policy
                };

                // Test the processHarHabituch method
                Test.startTest();
                String response = HarHabituchService.processHarHabituch(
                    testPayload
                );
                Test.stopTest();

                // Verify response
                System.assertEquals(
                    'Successfully received data and queued for processing.',
                    response,
                    'Expected success message.'
                );

                // Verify the job was enqueued
                List<AsyncApexJob> jobs = [
                    SELECT Id, JobType, Status
                    FROM AsyncApexJob
                    WHERE JobType = 'Queueable'
                ];
                System.assert(
                    jobs.size() > 0,
                    'Expected at least one Queueable job to be enqueued.'
                );
            }
        }
    }

    @isTest
    static void testProcessHarHabituchLogNotFound() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Prepare test payload with a non-existent logRecordId
                HarHabituchWrapper.HarHabituchPayload testPayload = new HarHabituchWrapper.HarHabituchPayload();
                Id clientRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                    .get('Client')
                    .getRecordTypeId();

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Har_Habituch')
                    .getRecordTypeId();

                Contact contact = new Contact(
                    firstName = 'test contact',
                    LastName = 'test',
                    RecordTypeId = clientRecordTypeId
                );
                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'test log',
                    RecordTypeId = logRecordTypeId
                );

                testPayload.recordId = contact.Id;
                testPayload.logRecordId = log.Id;

                HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
                policy.POLICY_NUMBER = 'POL12345';
                policy.MAIN_BRANCH = 'Health';
                policy.PRODUCT_TYPE = 'Life Insurance';
                policy.ACTIVE = 'Yes';
                policy.TAG = 'LIFE';
                policy.COMPANY = '100005';

                HarHabituchWrapper.Covers cover = new HarHabituchWrapper.Covers();
                cover.SECONDARY_BRANCH = 'Dental';
                cover.START_DATE = '2025-01-01';
                cover.END_DATE = '2030-01-01';
                cover.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover.PREMIUME_TYPE = '1';
                cover.PLAN_CLASTIFIED = '2';

                policy.covers = new List<HarHabituchWrapper.Covers>{ cover };
                testPayload.policies = new List<HarHabituchWrapper.PolicyPayload>{
                    policy
                };

                // Test the processHarHabituch method
                Test.startTest();
                String response = HarHabituchService.processHarHabituch(
                    testPayload
                );
                Test.stopTest();

                // Verify response
                System.assertEquals(
                    'log id not found!.',
                    response,
                    'Expected log ID not found message.'
                );
            }
        }
    }

    @isTest
    static void testProcessHarHabituchWithException() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Prepare test payload with a non-existent logRecordId
                HarHabituchWrapper.HarHabituchPayload testPayload = new HarHabituchWrapper.HarHabituchPayload();
                Id clientRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                    .get('Client')
                    .getRecordTypeId();

                Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Har_Habituch')
                    .getRecordTypeId();

                Contact contact = new Contact(
                    firstName = 'test contact',
                    LastName = 'test',
                    RecordTypeId = clientRecordTypeId
                );
                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'test log',
                    RecordTypeId = logRecordTypeId
                );

                testPayload.recordId = contact.Id;
                testPayload.logRecordId = log.Id;

                HarHabituchWrapper.PolicyPayload policy = new HarHabituchWrapper.PolicyPayload();
                policy.POLICY_NUMBER = 'POL12345';
                policy.MAIN_BRANCH = 'Health';
                policy.PRODUCT_TYPE = 'Life Insurance';
                policy.ACTIVE = 'Yes';
                policy.TAG = 'LIFE';
                policy.COMPANY = '100005';

                HarHabituchWrapper.Covers cover = new HarHabituchWrapper.Covers();
                cover.SECONDARY_BRANCH = 'Dental';
                cover.START_DATE = '2025-01-01';
                cover.END_DATE = '2030-01-01';
                cover.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover.PREMIUME_TYPE = '1';
                cover.PLAN_CLASTIFIED = '2';

                policy.covers = new List<HarHabituchWrapper.Covers>{ cover };
                testPayload.policies = new List<HarHabituchWrapper.PolicyPayload>{
                    policy
                };

                // Test the processHarHabituch method
                Test.startTest();
                String response = HarHabituchService.processHarHabituch(
                    testPayload
                );
                Test.stopTest();

                // Verify response
                System.assertEquals(
                    'log id not found!.',
                    response,
                    'Expected log ID not found message.'
                );
            }
        }
    }
}