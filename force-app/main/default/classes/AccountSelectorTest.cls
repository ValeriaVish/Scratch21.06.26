@isTest
class AccountSelectorTest {
    @TestSetup
    static void makeData() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        User standardUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        // System.runAs creates a new transaction scope, avoiding MIXED_DML_OPERATION.
        // Running as the current test-framework admin satisfies the Insurance Companies validation rule.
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
        List<Account> accounts = [SELECT Id FROM Account LIMIT 1];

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
                List<Account> queriedAccounts = new AccountSelector()
                    .selectById(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{ Account.Id }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedAccounts.size(),
                    'The query should return only one account record'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedAccounts[0].Id,
                    'The two account\'s IDs should be same since the same account Id was queried'
                );
            }

        }
    }

    @isTest
    static void testSelectAllAndExcludeId() {
        List<Account> accounts = [SELECT Id FROM Account LIMIT 1];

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
                List<Account> queriedAccounts = new AccountSelector()
                    .selectAllAndExcludeId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{ Account.Id }
                    );

                //Assert
                Assert.areEqual(
                    4,
                    queriedAccounts.size(),
                    'The query should return only 4 account record that exclude the Id in the query'
                );

                Assert.areNotEqual(
                    accounts[0].Id,
                    queriedAccounts[0].Id,
                    'The two account\'s IDs should not be same since the query excludes the account Id'
                );
            }

        }
    }

    @isTest
    static void testInsuranceCompanyCreation_BlockedForNonAdmin() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            Assert.fail('Standard test user not found');
        }
        User user = users[0];

        Id insuranceCompaniesRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        System.runAs(user) {
            try {
                insert new Account(
                    Name = 'Attempted Insurance Co',
                    RecordTypeId = insuranceCompaniesRecordTypeId,
                    ProFin__Carrier_Email__c = 'test@test.com',
                    ProFin__Vat_Number__c = '999999999'
                );
                Assert.fail(
                    'Expected validation rule to block non-admin Insurance Company creation'
                );
            } catch (DmlException e) {
                Assert.isTrue(
                    e.getMessage()
                        .contains(
                            'Only System Administrators can create Insurance Companies records'
                        ),
                    'DmlException should contain the validation rule message'
                );
            }
        }
    }

    @isTest
    static void testSearchAccountAndExcludeId() {
        List<Account> accounts = [SELECT Id FROM Account LIMIT 1];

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
                List<Account> queriedAccounts = new AccountSelector()
                    .searchAccountAndExcludeId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{ Account.Id },
                        'Test'
                    );

                //Assert
                Assert.areEqual(
                    3,
                    queriedAccounts.size(),
                    'The query should return only 4 account record that exclude the Id in the query, and has the search term'
                );

                Assert.areNotEqual(
                    accounts[0].Id,
                    queriedAccounts[0].Id,
                    'The two account\'s IDs should not be same since the query excludes the account Id'
                );
            }

        }
    }
}