public interface IAccountService {
    List<Account> getAccounts(String mainAccountId);
    List<Account> searchAccounts(String searchTerm, String mainAccountId);
    void mergeAccount(String mainAccountId, String accountToBeMergedId);
}