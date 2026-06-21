@isTest
public class MockLifePolicySelector extends BaseSelector implements ILifePolicySelector {
    public List<Life_Policy__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Life_Policy__c>{
            new Life_Policy__c(Id = idSet?.iterator().next())
        };
    }

    public List<Life_Policy__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Life_Policy__c>{
            new Life_Policy__c(
                Id = TestUtility.getFakeId(Life_Policy__c.getSObjectType()),
                Household__c = idSet?.iterator().next()
            )
        };
    }
}