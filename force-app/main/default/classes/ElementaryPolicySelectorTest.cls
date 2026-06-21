@isTest
class ElementaryPolicySelectorTest {
    @TestSetup
    static void makeData() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        User standardUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Account insuranceCompany = TestDataFactory.createInsuranceCompany();
            System.runAs(standardUser) {
                TestDataFactory.createTestDataWithInsuranceCompany(
                    insuranceCompany
                );
            }
        }
    }

    @isTest
    static void testSelectById() {
        List<Elementary_Policy__c> elementaryPolicies = [
            SELECT Id, Household__c
            FROM Elementary_Policy__c
            LIMIT 1
        ];

        //Act
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                List<Elementary_Policy__c> queriedElementaryPolicies = new ElementaryPolicySelector()
                    .selectById(
                        new Set<Id>{ elementaryPolicies[0].Id },
                        new List<Schema.SObjectField>{
                            Elementary_Policy__c.Id,
                            Elementary_Policy__c.Household__c
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedElementaryPolicies.size(),
                    'The query should return only one object'
                );

                Assert.areEqual(
                    elementaryPolicies[0].Id,
                    queriedElementaryPolicies[0].Id,
                    'The two Elementary_Policy__c\'s IDs should be same since the same Elementary Policy Id was queried'
                );

                Assert.areEqual(
                    elementaryPolicies[0].Household__c,
                    queriedElementaryPolicies[0].Household__c,
                    'The two Elementary_Policy__c\'s Household should be same since the same Elementary Policy Id was queried'
                );
            }

        }
    }

    @isTest
    static void testSelectByAccountId() {
        List<Account> accounts = [
            SELECT Id, Name
            FROM Account
            WHERE Name = 'Account Test 1'
            LIMIT 1
        ];

        //Act
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                List<Elementary_Policy__c> queriedElementaryPolicies = new ElementaryPolicySelector()
                    .selectByAccountId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{
                            Elementary_Policy__c.Id,
                            Elementary_Policy__c.Household__c,
                            Elementary_Policy__c.Name
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedElementaryPolicies.size(),
                    'The query should return only one Elementary_Policy__c record'
                );

                Assert.areEqual(
                    'Test',
                    queriedElementaryPolicies[0].Name,
                    'An elementary policy with the name \'Test\' should be returned'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedElementaryPolicies[0].Household__c,
                    'The queried elementary policy\'s household should be equal to account Id'
                );
            }

        }
    }
}