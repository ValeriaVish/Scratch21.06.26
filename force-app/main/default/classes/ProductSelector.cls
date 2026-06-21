public with sharing class ProductSelector extends BaseSelector implements IProductSelector {
    public List<Product__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Product__c WHERE Id IN :ids';
        return (List<Product__c>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }

    public List<Product__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Product__c WHERE Carrier__c IN :ids';
        return (List<Product__c>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }
}