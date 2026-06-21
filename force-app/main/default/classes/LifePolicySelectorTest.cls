@isTest
class LifePolicySelectorTest {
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
        List<Life_Policy__c> lifePolicies = [
            SELECT Id, Household__c
            FROM Life_Policy__c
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
                List<Life_Policy__c> queriedLifePolicies = new LifePolicySelector()
                    .selectById(
                        new Set<Id>{ lifePolicies[0].Id },
                        new List<Schema.SObjectField>{
                            Life_Policy__c.Id,
                            Life_Policy__c.Household__c
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedLifePolicies.size(),
                    'The query should return only one life policy record'
                );

                Assert.areEqual(
                    lifePolicies[0].Id,
                    queriedLifePolicies[0].Id,
                    'The two Life_Policy__c\'s IDs should be same since the same Life Policy Id was queried'
                );

                Assert.areEqual(
                    lifePolicies[0].Household__c,
                    queriedLifePolicies[0].Household__c,
                    'The two Life_Policy__c\'s Household should be same since the same Life Policy Id was queried'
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
                List<Life_Policy__c> queriedLifePolicies = new LifePolicySelector()
                    .selectByAccountId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{
                            Life_Policy__c.Id,
                            Life_Policy__c.Household__c,
                            Life_Policy__c.Name
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedLifePolicies.size(),
                    'The query should return only one Life_Policy__c record'
                );

                Assert.areEqual(
                    'Test',
                    queriedLifePolicies[0].Name,
                    'A life policy with the name \'Test\' should be returned'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedLifePolicies[0].Household__c,
                    'The queried life policy\'s household should be equal to account Id'
                );
            }

        }
    }
}