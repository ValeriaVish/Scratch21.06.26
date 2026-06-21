public with sharing class AccountController {
    private static IAccountService accountService = new accountService();

    @AuraEnabled(cacheable=true)
    public static List<Account> getAccounts(String mainAccountId) {
        try {
            return accountService.getAccounts(mainAccountId);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static List<Account> searchAccounts(
        String searchTerm,
        String mainAccountId
    ) {
        try {
            return accountService.searchAccounts(searchTerm, mainAccountId);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static void mergeAccount(
        String mainAccountId,
        String accountToBeMergedId
    ) {
        try {
            accountService.mergeAccount(mainAccountId, accountToBeMergedId);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @TestVisible
    private static void withMock(IAccountService mockedAccountService) {
        accountService = mockedAccountService;
    }
}