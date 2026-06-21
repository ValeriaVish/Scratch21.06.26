@isTest
class AccountServiceTest {
    @isTest
    static void testGetAccounts() {
        //Arrange and Act
        DMLFactory dmlFactory = DMLFactory.getInstance().withMocks;

        List<Account> accounts = new AccountService(dmlFactory)
            .getAccounts(TestUtility.getFakeId(Account.getSObjectType()));

        //Assert
        Assert.areEqual(2, accounts.size(), '2 accounts should be returend');
        Assert.areEqual(
            'Test Account 1',
            accounts[0].Name,
            'Expected account name \'Test Account 1\' not returned!'
        );
        Assert.areEqual(
            'Test Account 2',
            accounts[1].Name,
            'Expected account name \'Test Account 2\' not returned!'
        );
    }

    @isTest
    static void testSearchAccounts() {
        //Arrange and Act
        DMLFactory dmlFactory = DMLFactory.getInstance().withMocks;
        List<Account> accounts = new AccountService(dmlFactory)
            .searchAccounts(
                'Test',
                TestUtility.getFakeId(Account.getSObjectType())
            );

        //Assert
        Assert.areEqual(2, accounts.size(), '2 accounts should be returned');
        Assert.areEqual(
            'Test Account 1',
            accounts[0].Name,
            'Expected account name \'Test Account 1\' not returned!'
        );
        Assert.areEqual(
            'Test Account 2',
            accounts[1].Name,
            'Expected account name \'Test Account 2\' not returned!'
        );
    }

    @isTest
    static void testMergeAccount() {
        //Arrange
        DMLFactory dmlFactory = DMLFactory.getInstance().withMocks;

        String mainAccountId = TestUtility.getFakeId(Account.getSObjectType());
        String accountToBeMerged = TestUtility.getFakeId(
            Account.getSObjectType()
        );

        //Act
        new AccountService(dmlFactory)
            .mergeAccount(mainAccountId, accountToBeMerged);

        //Assert
        Assert.areEqual(
            6,
            DMLMock.updatedRecords.size(),
            '6 records should be updated'
        );
        Assert.areEqual(
            1,
            DMLMock.deletedRecords.size(),
            '1 record should be deleted'
        );
    }
}