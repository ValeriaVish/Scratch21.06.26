@isTest
class ContentDocumentLinkSelectorTest {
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
        List<Account> accounts = [
            SELECT Id, Name
            FROM Account
            WHERE Name = 'Account Test 1'
            LIMIT 1
        ];

        List<ContentDocumentLink> cdls = [
            SELECT Id, LinkedEntityId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :accounts[0].Id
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
                List<ContentDocumentLink> queriedCdls = new ContentDocumentLinkSelector()
                    .selectById(
                        new Set<Id>{ cdls[0].Id },
                        new List<Schema.SObjectField>{
                            ContentDocumentLink.Id,
                            ContentDocumentLink.LinkedEntityId
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedCdls.size(),
                    'The query should return only one object'
                );

                Assert.areEqual(
                    cdls[0].Id,
                    queriedCdls[0].Id,
                    'The two ContentDocumentLink\'s IDs should be same since the same ContentDocumentLink Id was queried'
                );

                Assert.areEqual(
                    cdls[0].LinkedEntityId,
                    queriedCdls[0].LinkedEntityId,
                    'The two ContentDocumentLink\'s LinkedEntityId should be same since the same ContentDocumentLink Id was queried'
                );
            }

        }
    }

    @isTest
    static void testSelectByLinkedEntityId() {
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
                List<ContentDocumentLink> queriedCdls = new ContentDocumentLinkSelector()
                    .selectByLinkedEntityId(
                        new Set<Id>{ accounts[0].Id },
                        new List<Schema.SObjectField>{
                            ContentDocumentLink.Id,
                            ContentDocumentLink.LinkedEntityId
                        }
                    );

                //Assert
                Assert.areEqual(
                    1,
                    queriedCdls.size(),
                    'The query should return only one ContentDocumentLink object'
                );

                Assert.areEqual(
                    accounts[0].Id,
                    queriedCdls[0].LinkedEntityId,
                    'The queried ContentDocumentLink\'s LinkedEntityId should be equal to account Id'
                );
            }

        }
    }
}