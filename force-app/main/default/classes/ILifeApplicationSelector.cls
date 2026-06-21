public interface ILifeApplicationSelector {
    List<Life_Application__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<Life_Application__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );
}