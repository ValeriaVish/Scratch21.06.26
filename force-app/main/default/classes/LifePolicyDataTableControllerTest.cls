@IsTest
public class LifePolicyDataTableControllerTest {
    @TestSetup
    static void setupTestData() {
        ProFin__Finance_Consult__c potential = new ProFin__Finance_Consult__c(
            Name = 'Test Potential'
        );
        insert potential;

        ProFin__Life_Policy__c policy = new ProFin__Life_Policy__c(
            Name = 'Test Policy',
            ProFin__Potential__c = potential.Id,
            ProFin__Policy_Number__c = '12345',
            ProFin__Agent_Recommendations__c = 'Recommendation text'
        );
        insert policy;
    }

    @IsTest
    static void testGetRelatedLifePolicies_withData() {
        // Get the Potential Id from test setup
        Id potentialId = [SELECT Id FROM ProFin__Finance_Consult__c LIMIT 1].Id;

        Test.startTest();
        List<ProFin__Life_Policy__c> result = LifePolicyDataTableController.getRelatedLifePolicies(
            potentialId,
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
        // Pass a random Id that does not match any ProFin__Life_Policy__c
        Id fakeId = '001000000000001AAA'; // dummy 18-char Id, not matching any Potential

        Test.startTest();
        List<ProFin__Life_Policy__c> result = LifePolicyDataTableController.getRelatedLifePolicies(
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