@isTest
public class HarHabituchWrapperTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testHarHabituchPayloadStructure() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create a test instance of HarHabituchPayload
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

                // Create a list of policies
                HarHabituchWrapper.PolicyPayload policy1 = new HarHabituchWrapper.PolicyPayload();
                policy1.POLICY_NUMBER = 'POL12345';
                policy1.MAIN_BRANCH = 'Health';
                policy1.PRODUCT_TYPE = 'Life Insurance';
                policy1.ACTIVE = '1';
                policy1.TAG = 'HEALTH';
                policy1.COMPANY = '10000005';

                // Create a list of covers for the policy
                HarHabituchWrapper.Covers cover1 = new HarHabituchWrapper.Covers();
                cover1.SECONDARY_BRANCH = 'Dental';
                cover1.START_DATE = '2025-01-01';
                cover1.END_DATE = '2030-01-01';
                cover1.PREMIUME_AMOUNT_IN_NIS = '1000';
                cover1.PREMIUME_TYPE = '1';
                cover1.PLAN_CLASTIFIED = '2';

                HarHabituchWrapper.Covers cover2 = new HarHabituchWrapper.Covers();
                cover2.SECONDARY_BRANCH = 'Vision';
                cover2.START_DATE = '2025-01-01';
                cover2.END_DATE = '2028-01-01';
                cover2.PREMIUME_AMOUNT_IN_NIS = '500';
                cover2.PREMIUME_TYPE = '1';
                cover2.PLAN_CLASTIFIED = '2';

                // Assign covers to the policy
                policy1.covers = new List<HarHabituchWrapper.Covers>{
                    cover1,
                    cover2
                };

                // Add policy to the payload
                testPayload.policies = new List<HarHabituchWrapper.PolicyPayload>{
                    policy1
                };

                System.assertEquals(
                    contact.Id,
                    testPayload.recordId,
                    'RecordId did not match.'
                );
                System.assertEquals(
                    log.Id,
                    testPayload.logRecordId,
                    'LogRecordId did not match.'
                );
                System.assertEquals(
                    1,
                    testPayload.policies.size(),
                    'There should be one policy in the payload.'
                );

                // Validate the first policy
                HarHabituchWrapper.PolicyPayload actualPolicy = testPayload.policies[0];
                System.assertEquals(
                    'POL12345',
                    actualPolicy.POLICY_NUMBER,
                    'Policy number did not match.'
                );
                System.assertEquals(
                    'Health',
                    actualPolicy.MAIN_BRANCH,
                    'Main branch did not match.'
                );
                System.assertEquals(
                    'Life Insurance',
                    actualPolicy.PRODUCT_TYPE,
                    'Product type did not match.'
                );
                System.assertEquals(
                    '1',
                    actualPolicy.ACTIVE,
                    'Active status did not match.'
                );
                System.assertEquals(
                    'HEALTH',
                    actualPolicy.TAG,
                    'Tag did not match.'
                );
                System.assertEquals(
                    '10000005',
                    actualPolicy.COMPANY,
                    'Company did not match.'
                );

                System.assertEquals(
                    2,
                    actualPolicy.covers.size(),
                    'There should be two covers.'
                );

                // Validate the first cover
                HarHabituchWrapper.Covers actualCover1 = actualPolicy.covers[0];
                System.assertEquals(
                    'Dental',
                    actualCover1.SECONDARY_BRANCH,
                    'Secondary branch did not match.'
                );
                System.assertEquals(
                    '2025-01-01',
                    actualCover1.START_DATE,
                    'Start date did not match.'
                );
                System.assertEquals(
                    '2030-01-01',
                    actualCover1.END_DATE,
                    'End date did not match.'
                );
                System.assertEquals(
                    '1000',
                    actualCover1.PREMIUME_AMOUNT_IN_NIS,
                    'Premium amount did not match.'
                );
                System.assertEquals(
                    '1',
                    actualCover1.PREMIUME_TYPE,
                    'Premium type did not match.'
                );
                System.assertEquals(
                    '2',
                    actualCover1.PLAN_CLASTIFIED,
                    'Plan classified did not match.'
                );

                // Validate the second cover
                HarHabituchWrapper.Covers actualCover2 = actualPolicy.covers[1];
                System.assertEquals(
                    'Vision',
                    actualCover2.SECONDARY_BRANCH,
                    'Secondary branch did not match.'
                );
                System.assertEquals(
                    '2025-01-01',
                    actualCover2.START_DATE,
                    'Start date did not match.'
                );
                System.assertEquals(
                    '2028-01-01',
                    actualCover2.END_DATE,
                    'End date did not match.'
                );
                System.assertEquals(
                    '500',
                    actualCover2.PREMIUME_AMOUNT_IN_NIS,
                    'Premium amount did not match.'
                );
                System.assertEquals(
                    '1',
                    actualCover2.PREMIUME_TYPE,
                    'Premium type did not match.'
                );
                System.assertEquals(
                    '2',
                    actualCover2.PLAN_CLASTIFIED,
                    'Plan classified did not match.'
                );
            }
        }
    }
}