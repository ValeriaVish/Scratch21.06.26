public interface IElementaryPolicySelector {
    List<Elementary_Policy__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<Elementary_Policy__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );
}