@isTest
public class GetPolicyHtmlTableTest {
    @isTest
    static void testGetPolicyHtmlTable() {
        // Create a test life policy record
        ProFin__Life_Policy__c testPolicy = new ProFin__Life_Policy__c(
            Name = 'Test Policy',
            ProFin__Policy_Number__c = '123456',
            ProFin__Agent_Recommendations__c = 'Recommendation A',
            ProFin__Policy_Status__c = 'Active'
        );
        insert testPolicy;

        // Prepare the request object
        GetPolicyHtmlTable.Request request = new GetPolicyHtmlTable.Request();
        request.LifePoliciesIds = new List<ProFin__Life_Policy__c>{
            testPolicy
        };

        List<GetPolicyHtmlTable.Request> requestList = new List<GetPolicyHtmlTable.Request>{
            request
        };

        // Call the method
        Test.startTest();
        List<String> results = GetPolicyHtmlTable.getPolicyHtmlTable(
            requestList
        );
        Test.stopTest();

        // Assert result
        System.assertEquals(1, results.size(), 'Should return one HTML table');
        String html = results[0];
        System.assert(
            html.contains('Test Policy'),
            'HTML should contain the policy name'
        );
        System.assert(
            html.contains('123456'),
            'HTML should contain the policy number'
        );
        System.assert(
            html.contains('Recommendation A'),
            'HTML should contain the agent recommendations'
        );
    }
}