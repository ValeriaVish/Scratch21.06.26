public with sharing class FinanceConsultSelector extends BaseSelector implements IFinanceConsultSelector {
    public List<Finance_Consult__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Finance_Consult__c WHERE Id IN :ids';
        return (List<Finance_Consult__c>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }

    public List<Finance_Consult__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };

        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM Finance_Consult__c WHERE Client__c IN :ids';
        return (List<Finance_Consult__c>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }
}