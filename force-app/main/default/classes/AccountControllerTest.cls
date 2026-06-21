@isTest
class AccountControllerTest {
    @isTest
    static void testGetAccounts() {
        List<Account> accounts = new List<Account>{
            new Account(
                Id = TestUtility.getFakeId(Account.getSObjectType()),
                Name = 'Test Account 1'
            )
        };
        Map<String, Object> methodReturnValues = new Map<String, Object>{
            'getAccounts' => accounts
        };

        MockProvider mockProvider = MockUtil.getInstance(methodReturnValues);
        IAccountService accountService = (IAccountService) MockUtil.createMock(
            IAccountService.class,
            mockProvider
        );

        AccountController.withMock(accountService);

        List<Account> accountsReturned = AccountController.getAccounts(
            TestUtility.getFakeId(Account.getSObjectType())
        );

        Assert.areEqual(
            accounts,
            accountsReturned,
            'The accounts returned should be equal to the account seeded with the mocked class'
        );

        Assert.areEqual(
            1,
            mockProvider.getInvocationCount('getAccounts'),
            'The method getAccounts should only be invoked once'
        );
    }

    @isTest
    static void testSearchAccounts() {
        List<Account> accounts = new List<Account>{
            new Account(
                Id = TestUtility.getFakeId(Account.getSObjectType()),
                Name = 'Test Account 2'
            )
        };
        Map<String, Object> methodReturnValues = new Map<String, Object>{
            'searchAccounts' => accounts
        };

        MockProvider mockProvider = MockUtil.getInstance(methodReturnValues);
        IAccountService accountService = (IAccountService) MockUtil.createMock(
            IAccountService.class,
            mockProvider
        );

        AccountController.withMock(accountService);

        List<Account> accountsReturned = AccountController.searchAccounts(
            'test',
            TestUtility.getFakeId(Account.getSObjectType())
        );

        Assert.areEqual(
            accounts,
            accountsReturned,
            'The accounts returned should be equal to the account seeded with the mocked class'
        );

        Assert.areEqual(
            1,
            mockProvider.getInvocationCount('searchAccounts'),
            'The method getAccounts should only be invoked once'
        );
    }

    @isTest
    static void testMergeAccount() {
        Map<String, Object> methodReturnValues = new Map<String, Object>{
            'mergeAccount' => null
        };
        MockProvider mockProvider = MockUtil.getInstance(methodReturnValues);
        IAccountService accountService = (IAccountService) MockUtil.createMock(
            IAccountService.class,
            mockProvider
        );

        AccountController.withMock(accountService);

        AccountController.mergeAccount(
            TestUtility.getFakeId(Account.getSObjectType()),
            TestUtility.getFakeId(Account.getSObjectType())
        );

        Assert.areEqual(
            1,
            mockProvider.getInvocationCount('mergeAccount'),
            'The method getAccounts should only be invoked once'
        );
    }
}