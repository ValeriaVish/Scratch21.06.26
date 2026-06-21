@IsTest
public class LifePolicyDataTableControllerContactTest {
    @TestSetup
    static void setupTestData() {
        Contact client = new Contact(FirstName = 'Test', LastName = 'Client');
        insert client;

        ProFin__Life_Policy__c policy = new ProFin__Life_Policy__c(
            Name = 'Test Policy',
            ProFin__Insured_Person__c = client.Id,
            ProFin__Policy_Number__c = '12345',
            ProFin__Agent_Recommendations__c = 'Recommendation text'
        );
        insert policy;
    }

    @IsTest
    static void testGetRelatedLifePolicies_withData() {
        Id ClientId = [SELECT Id FROM Contact LIMIT 1].Id;

        Test.startTest();
        List<ProFin__Life_Policy__c> result = LifePolicyDataTableControllerContact.getRelatedLifePolicies(
            ClientId,
            null
        );
        Test.stopTest();

        System.assertNotEquals(
            0,
            result.size(),
            'Should return related policies'
        );
        System.assertEquals(
            'Test Policy',
            result[0].Name,
            'Returned record should match inserted one'
        );
    }

    @IsTest
    static void testGetRelatedLifePolicies_noData() {
        Id fakeId = '001000000000001AAA';

        Test.startTest();
        List<ProFin__Life_Policy__c> result = LifePolicyDataTableControllerContact.getRelatedLifePolicies(
            fakeId,
            null
        );
        Test.stopTest();

        System.assertEquals(
            0,
            result.size(),
            'Should return empty list when no related policies'
        );
    }
}