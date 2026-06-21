public with sharing class LifeApplicationSelector extends BaseSelector implements ILifeApplicationSelector {
    public List<Life_Application__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Life_Application__c WHERE Id IN :ids';
        return (List<Life_Application__c>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }

    public List<Life_Application__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Life_Application__c WHERE Account__c IN :ids';
        return (List<Life_Application__c>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }
}