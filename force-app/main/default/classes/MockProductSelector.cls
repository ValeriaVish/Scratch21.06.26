@isTest
public class MockProductSelector extends BaseSelector implements IProductSelector {
    public List<Product__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Product__c>{
            new Product__c(Id = idSet?.iterator().next())
        };
    }

    public List<Product__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Product__c>{
            new Product__c(
                Id = TestUtility.getFakeId(Product__c.getSObjectType()),
                Carrier__c = idSet?.iterator().next()
            )
        };
    }
}