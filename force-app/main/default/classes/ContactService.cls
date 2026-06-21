public with sharing class ContactService {
    public List<Contact> getRelatedContacts(Set<Id> contactIdSet) {
        List<Contact> contacts = [
            SELECT Id, Name, Phone
            FROM Contact
            WHERE Id = :contactIdSet
            WITH USER_MODE
        ];
        return contacts;
    }
}