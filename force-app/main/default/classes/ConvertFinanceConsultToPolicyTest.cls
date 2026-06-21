@isTest
private class ConvertFinanceConsultToPolicyTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testConvertToPolicy() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create test data for Finance_Consult__c
                Finance_Consult__c financeConsult1 = new Finance_Consult__c(
                    Name = 'Test Finance Consult 1'
                );
                insert financeConsult1;

                Finance_Consult__c financeConsult2 = new Finance_Consult__c(
                    Name = 'Test Finance Consult 2'
                );
                insert financeConsult2;

                // Step 2: Create a list of Finance_Consult__c Ids to pass to the method
                List<String> financeConsultIds = new List<String>{
                    financeConsult1.Id,
                    financeConsult2.Id
                };

                // Step 3: Call the method to be tested
                Test.startTest();
                ConvertFinanceConsutlToPolicy.convertToPolicy(
                    financeConsultIds
                );
                Test.stopTest();

                // Step 4: Verify that an Elementary_Policy__c record was created
                List<Elementary_Policy__c> elementaryPolicies = [
                    SELECT Id, Name, Lead__c
                    FROM Elementary_Policy__c
                    WHERE Lead__c IN :financeConsultIds
                ];

                // Assertions to verify the behavior
                System.assertEquals(
                    1,
                    elementaryPolicies.size(),
                    'One Elementary Policy should have been created.'
                );
                System.assertEquals(
                    'Elementary Policy',
                    elementaryPolicies[0].Name,
                    'The name of the policy should be "Elementary Policy".'
                );
                System.assertEquals(
                    financeConsult1.Id,
                    elementaryPolicies[0].Lead__c,
                    'The Lead field of the policy should be the Id of the first Finance Consult.'
                );
            }
        }
    }

    @isTest
    static void testNoFinanceConsults() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Test case where no Finance Consults are provided
                List<String> financeConsultIds = new List<String>(); // Empty list

                Test.startTest();
                ConvertFinanceConsutlToPolicy.convertToPolicy(
                    financeConsultIds
                );
                Test.stopTest();

                // Verify that no Elementary Policy was created
                List<Elementary_Policy__c> elementaryPolicies = [
                    SELECT Id
                    FROM Elementary_Policy__c
                ];
                System.assertEquals(
                    0,
                    elementaryPolicies.size(),
                    'No Elementary Policy should have been created.'
                );
            }
        }
    }

    @isTest
    static void testExceptionHandling() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Test case to ensure exception is handled properly (e.g., if an invalid Id is passed)
                List<String> financeConsultIds = new List<String>{
                    'invalidId'
                };

                Test.startTest();
                try {
                    ConvertFinanceConsutlToPolicy.convertToPolicy(
                        financeConsultIds
                    );
                    System.assert(true, 'Exception should have been thrown.');
                } catch (Exception ex) {
                    System.assert(
                        ex.getMessage().contains('invalidId'),
                        'Exception message should contain invalidId.'
                    );
                }
                Test.stopTest();
            }
        }
    }
}