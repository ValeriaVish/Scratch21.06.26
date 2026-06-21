public interface IAccountSelector {
    List<Account> selectById(
        Set<Id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<Account> selectAllAndExcludeId(
        Set<Id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<Account> searchAccountAndExcludeId(
        Set<Id> idSet,
        List<Schema.SObjectField> fieldsToSelect,
        String searchTerm
    );
}