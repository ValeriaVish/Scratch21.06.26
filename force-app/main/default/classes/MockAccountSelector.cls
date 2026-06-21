@isTest
public class MockAccountSelector extends BaseSelector implements IAccountSelector {
    public List<Account> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        String accountHouseholdRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        return new List<Account>{
            new Account(
                Id = idSet?.iterator().next(),
                Name = 'Test Account',
                RecordTypeId = accountHouseholdRecordTypeId
            )
        };
    }

    public List<Account> selectAllAndExcludeId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    ) {
        String accountHouseholdRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        return new List<Account>{
            new Account(
                Id = TestUtility.getFakeId(Account.getSObjectType()),
                Name = 'Test Account 1',
                RecordTypeId = accountHouseholdRecordTypeId
            ),
            new Account(
                Id = TestUtility.getFakeId(Account.getSObjectType()),
                Name = 'Test Account 2',
                RecordTypeId = accountHouseholdRecordTypeId
            )
        };
    }

    public List<Account> searchAccountAndExcludeId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect,
        String searchTerm
    ) {
        String accountHouseholdRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        return new List<Account>{
            new Account(
                Id = TestUtility.getFakeId(Account.getSObjectType()),
                Name = 'Test Account 1',
                RecordTypeId = accountHouseholdRecordTypeId
            ),
            new Account(
                Id = TestUtility.getFakeId(Account.getSObjectType()),
                Name = 'Test Account 2',
                RecordTypeId = accountHouseholdRecordTypeId
            )
        };
    }
}