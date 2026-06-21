@IsTest
public class MockFinanceConsultSelector extends BaseSelector implements IFinanceConsultSelector {
    public List<Finance_Consult__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        String financeConsultGeneralRecordTypeId = SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
            .get('General')
            .getRecordTypeId();

        return new List<Finance_Consult__c>{
            new Finance_Consult__c(
                Id = idSet?.iterator().next(),
                First_Name__c = 'Test',
                Last_Name__c = 'Test FC',
                RecordTypeId = financeConsultGeneralRecordTypeId
            )
        };
    }

    public List<Finance_Consult__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        String financeConsultGeneralRecordTypeId = SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
            .get('General')
            .getRecordTypeId();

        return new List<Finance_Consult__c>{
            new Finance_Consult__c(
                Id = TestUtility.getFakeId(Finance_Consult__c.getSObjectType()),
                First_Name__c = 'Test',
                Last_Name__c = 'Test FC',
                Client__c = idSet?.iterator().next(),
                RecordTypeId = financeConsultGeneralRecordTypeId
            )
        };
    }
}