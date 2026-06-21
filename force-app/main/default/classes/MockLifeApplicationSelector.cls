@isTest
public class MockLifeApplicationSelector extends BaseSelector implements ILifeApplicationSelector {
    public List<Life_Application__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Life_Application__c>{
            new Life_Application__c(Id = idSet?.iterator().next())
        };
    }

    public List<Life_Application__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Life_Application__c>{
            new Life_Application__c(
                Id = TestUtility.getFakeId(
                    Life_Application__c.getSObjectType()
                ),
                Account__c = idSet?.iterator().next()
            )
        };
    }
}