public with sharing class ContentDocumentLinkSelector extends BaseSelector implements IContentDocumentLinkSelector {
    public List<ContentDocumentLink> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM ContentDocumentLink WHERE Id IN :ids';
        return (List<ContentDocumentLink>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }

    public List<ContentDocumentLink> selectByLinkedEntityId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Map<String, Object> bindMap = new Map<String, Object>{ 'ids' => idSet };
        String queryString =
            'SELECT ' +
            this.generateFieldNames(fieldsToSelect) +
            ' FROM ContentDocumentLink WHERE LinkedEntityId IN :ids';
        return (List<ContentDocumentLink>) Database.queryWithBinds(
            queryString,
            bindMap,
            AccessLevel.USER_MODE
        );
    }
}