@isTest
public class MockContentDocumentLinkSelector extends BaseSelector implements IContentDocumentLinkSelector {
    public List<ContentDocumentLink> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<ContentDocumentLink>{
            new ContentDocumentLink(Id = idSet?.iterator().next())
        };
    }

    public List<ContentDocumentLink> selectByLinkedEntityId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<ContentDocumentLink>{
            new ContentDocumentLink(
                Id = TestUtility.getFakeId(
                    ContentDocumentLink.getSObjectType()
                ),
                LinkedEntityId = idSet?.iterator().next()
            )
        };
    }
}