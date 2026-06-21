@IsTest
public class MockContactSelector extends BaseSelector implements IContactSelector {
    public List<Contact> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        Account account = new Account(
            Id = TestUtility.getFakeId(Account.getSObjectType()),
            Name = 'Test Account'
        );
        String clientContactRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();

        return new List<Contact>{
            new Contact(
                Id = idSet?.iterator().next(),
                LastName = 'Test Contact',
                Household__c = account.Id,
                RecordTypeId = clientContactRecordTypeId
            )
        };
    }

    public List<Contact> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        String clientContactRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();

        return new List<Contact>{
            new Contact(
                Id = TestUtility.getFakeId(Contact.getSObjectType()),
                LastName = 'Test Contact',
                AccountId = idSet?.iterator().next(),
                RecordTypeId = clientContactRecordTypeId
            )
        };
    }
}