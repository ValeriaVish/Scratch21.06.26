@isTest
class LifeApplicationSelectorTest {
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
        List<Life_Application__c> lifeApplications = [
            SELECT Id, Account__c
            FROM Life_Application__c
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
                List<Life_Application__c> queriedLifeApplications = new LifeApplicationSelector()
                    .selectById(
                        new Set<Id>{ lifeApplications[0].Id },
                        new List<Schema.SObjectField>{
                            Life_Application__c.Id,
                            Life_Application__c.Account__c
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedLifeApplications.size(),
                    'The query should return only one application record'
                );

                Assert.areEqual(
                    lifeApplications[0].Id,
                    queriedLifeApplications[0].Id,
                    'The two Life_Application__c\'s IDs should be same since the same Application Id was queried'
                );

                Assert.areEqual(
                    lifeApplications[0].Account__c,
                    queriedLifeApplications[0].Account__c,
                    'The two Life_Application__c\'s Account should be same since the same Application Id was queried'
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
                List<Life_Application__c> queriedLifeApplications = new LifeApplicationSelector()
                    .selectByAccountId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{
                            Life_Application__c.Id,
                            Life_Application__c.Account__c,
                            Life_Application__c.Name
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedLifeApplications.size(),
                    'The query should return only one Life_Application__c record'
                );

                Assert.areEqual(
                    'Test',
                    queriedLifeApplications[0].Name,
                    'A application with the name \'Test\' should be returned'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedLifeApplications[0].Account__c,
                    'The queried application\'s account should be equal to account Id'
                );
            }

        }
    }
}