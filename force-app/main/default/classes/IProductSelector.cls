public interface IProductSelector {
    List<Product__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<Product__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );
}