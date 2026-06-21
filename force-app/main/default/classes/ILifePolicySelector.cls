public interface ILifePolicySelector {
    List<Life_Policy__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<Life_Policy__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );
}