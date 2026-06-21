@IsTest
class ContactSelectorTest {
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
        List<Contact> contacts = [SELECT Id, Household__c FROM Contact LIMIT 1];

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
                List<Contact> queriedContacts = new ContactSelector()
                    .selectById(
                        new Set<Id>{ contacts[0].Id },
                        new List<Schema.SObjectField>{
                            Contact.Id,
                            Contact.Household__c
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedContacts.size(),
                    'The query should return only one contact record'
                );

                Assert.areEqual(
                    contacts[0].Id,
                    queriedContacts[0].Id,
                    'The two contacts\'s IDs should be same since the same contact Id was queried'
                );

                Assert.areEqual(
                    contacts[0].Household__c,
                    queriedContacts[0].Household__c,
                    'The two contacts\'s Household__c should be same since the same contact Id was queried'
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
                List<Contact> queriedContacts = new ContactSelector()
                    .selectByAccountId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{
                            Contact.Id,
                            Contact.Household__c,
                            Contact.Name
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedContacts.size(),
                    'The query should return only one contact object'
                );

                Assert.areEqual(
                    'Contact Test 1',
                    queriedContacts[0].Name,
                    'A contact with the name \'Contact Test 1\' should be returned'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedContacts[0].Household__c,
                    'The queried contact\'s Household__c should be equal to account Id'
                );
            }

        }
    }
}