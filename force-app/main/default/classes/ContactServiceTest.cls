@isTest
public class ContactServiceTest {
    @isTest
    static void test_getRelatedContacts_returnsMatchingContacts() {
        Contact c1 = new Contact(
            LastName = 'ContactServiceTest1',
            Phone = '050-1111111'
        );
        Contact c2 = new Contact(
            LastName = 'ContactServiceTest2',
            Phone = '050-2222222'
        );
        insert new List<Contact>{ c1, c2 };

        Set<Id> contactIds = new Set<Id>{ c1.Id, c2.Id };
        ContactService svc = new ContactService();

        Test.startTest();
        List<Contact> results = svc.getRelatedContacts(contactIds);
        Test.stopTest();

        System.assertEquals(2, results.size(), 'Should return 2 contacts');
        Set<Id> returnedIds = new Set<Id>();
        for (Contact c : results) {
            returnedIds.add(c.Id);
        }
        System.assert(
            returnedIds.contains(c1.Id),
            'Should include first contact'
        );
        System.assert(
            returnedIds.contains(c2.Id),
            'Should include second contact'
        );
    }

    @isTest
    static void test_getRelatedContacts_emptySet_returnsEmpty() {
        ContactService svc = new ContactService();

        Test.startTest();
        List<Contact> results = svc.getRelatedContacts(new Set<Id>());
        Test.stopTest();

        System.assert(
            results.isEmpty(),
            'Should return empty list for empty ID set'
        );
    }

    @isTest
    static void test_getRelatedContacts_unknownId_returnsEmpty() {
        ContactService svc = new ContactService();

        Test.startTest();
        List<Contact> results = svc.getRelatedContacts(
            new Set<Id>{ UserInfo.getUserId() }
        );
        Test.stopTest();

        System.assert(
            results.isEmpty(),
            'Should return empty list when no matching contacts found'
        );
    }
}