@isTest
class FinanceConsultSelectorTest {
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
        List<Finance_Consult__c> financeConsults = [
            SELECT Id, Client__c
            FROM Finance_Consult__c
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
                List<Finance_Consult__c> queriedFinanceConsults = new FinanceConsultSelector()
                    .selectById(
                        new Set<Id>{ financeConsults[0].Id },
                        new List<Schema.SObjectField>{
                            Finance_Consult__c.Id,
                            Finance_Consult__c.Client__c
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedFinanceConsults.size(),
                    'The query should return only one record'
                );

                Assert.areEqual(
                    financeConsults[0].Id,
                    queriedFinanceConsults[0].Id,
                    'The two Finance_Consult__c\'s IDs should be same since the same Finance Consult Id was queried'
                );

                Assert.areEqual(
                    financeConsults[0].Client__c,
                    queriedFinanceConsults[0].Client__c,
                    'The two Finance Consult\'s Client should be same since the same Finance Consult Id was queried'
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
                List<Finance_Consult__c> queriedFinanceConsults = new FinanceConsultSelector()
                    .selectByAccountId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{
                            Finance_Consult__c.Id,
                            Finance_Consult__c.Client__c,
                            Finance_Consult__c.First_Name__c
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedFinanceConsults.size(),
                    'The query should return only one Finance Consult record'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedFinanceConsults[0].Client__c,
                    'The queried finance consult\'s client should be equal to account Id'
                );
            }

        }
    }
}