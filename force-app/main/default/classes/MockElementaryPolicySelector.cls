@isTest
public class MockElementaryPolicySelector extends BaseSelector implements IElementaryPolicySelector {
    public List<Elementary_Policy__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Elementary_Policy__c>{
            new Elementary_Policy__c(Id = idSet?.iterator().next())
        };
    }

    public List<Elementary_Policy__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        return new List<Elementary_Policy__c>{
            new Elementary_Policy__c(
                Id = TestUtility.getFakeId(
                    Elementary_Policy__c.getSObjectType()
                ),
                Household__c = idSet?.iterator().next()
            )
        };
    }
}