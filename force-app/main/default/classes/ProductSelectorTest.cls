@isTest
public class ProductSelectorTest {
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
        List<Product__c> products = [
            SELECT Id, Carrier__c
            FROM Product__c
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
                List<Product__c> queriedProducts = new ProductSelector()
                    .selectById(
                        new Set<Id>{ products[0].Id },
                        new List<Schema.SObjectField>{
                            Product__c.Id,
                            Product__c.Carrier__c
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedProducts.size(),
                    'The query should return only one record'
                );

                Assert.areEqual(
                    products[0].Id,
                    queriedProducts[0].Id,
                    'The two Product__c\'s IDs should be same since the same Product Id was queried'
                );

                Assert.areEqual(
                    products[0].Carrier__c,
                    queriedProducts[0].Carrier__c,
                    'The two Product\'s account should be same since the same Product was queried'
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
                List<Product__c> queriedProducts = new ProductSelector()
                    .selectByAccountId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{
                            Product__c.Id,
                            Product__c.Carrier__c,
                            Product__c.Name
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedProducts.size(),
                    'The query should return only one Product record'
                );

                Assert.areEqual(
                    'Test',
                    queriedProducts[0].Name,
                    'A product with the name \'Test\' should be returned'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedProducts[0].Carrier__c,
                    'The queried product\'s account should be equal to account Id'
                );
            }

        }
    }
}