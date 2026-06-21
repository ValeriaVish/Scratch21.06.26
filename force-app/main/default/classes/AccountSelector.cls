public with sharing class AccountSelector extends BaseSelector implements IAccountSelector {
    public List<Account> selectById(
        Set<Id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Account WHERE Id IN :ids';

        return (List<Account>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }

    public List<Account> selectAllAndExcludeId(
        Set<Id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Id householdRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        Map<String, Object> bindMap = new Map<String, Object>{
            'ids' => idSet,
            'householdRecordTypeId' => householdRecordTypeId
        };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Account WHERE Id NOT IN :ids AND RecordTypeId = :householdRecordTypeId';

        return (List<Account>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }

    public List<Account> searchAccountAndExcludeId(
        Set<Id> idSet,
        List<Schema.SObjectField> fieldsToSelect,
        String searchTerm
    ) {
        String sanitizedSearchTerm =
            '%' +
            String.escapeSingleQuotes(searchTerm) +
            '%';

        Id householdRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        Map<String, Object> bindMap = new Map<String, Object>{
            'ids' => idSet,
            'householdRecordTypeId' => householdRecordTypeId,
            'sanitizedSearchTerm' => sanitizedSearchTerm
        };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Account WHERE Id NOT IN :ids AND RecordTypeId = :householdRecordTypeId AND Name LIKE :sanitizedSearchTerm';

        return (List<Account>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }
}