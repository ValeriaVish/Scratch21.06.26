public interface IContentDocumentLinkSelector {
    List<ContentDocumentLink> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<ContentDocumentLink> selectByLinkedEntityId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );
}