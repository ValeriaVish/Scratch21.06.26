public with sharing class ContactController {
    @suppresswarnings('pmd.CognitiveComplexity')
    @AuraEnabled(cacheable=true)
    public static List<ContactWrapper> getRelatedContacts(String parentId) {
        try {
            Map<Id, String> contactMap = new Map<Id, String>();
            List<Family_Member__c> familyMembers = new FamilyMemberService()
                .getFamilyMembersOfContact(parentId);
            for (Family_Member__c familyMember : familyMembers) {
                if (familyMember.Client__c != parentId) {
                    if (!contactMap.containsKey(familyMember.Client__c)) {
                        contactMap.put(
                            familyMember.Client__c,
                            familyMember.Relation_Type__c
                        );
                    }
                }
                if (familyMember.Client_Family_Member__c != parentId) {
                    if (
                        !contactMap.containsKey(
                            familyMember.Client_Family_Member__c
                        )
                    ) {
                        contactMap.put(
                            familyMember.Client_Family_Member__c,
                            familyMember.Relation_Type__c
                        );
                    }
                }
            }
            List<Contact> relatedContacts = new ContactService()
                .getRelatedContacts(contactMap.keySet());
            List<ContactWrapper> contactWrapperList = new List<ContactWrapper>();
            for (Contact contact : relatedContacts) {
                String relationType = contactMap.get(contact.Id);
                contactWrapperList.add(
                    new ContactWrapper(contact, relationType)
                );
            }
            return contactWrapperList;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    public class ContactWrapper {
        @AuraEnabled
        public Contact contact;
        @AuraEnabled
        public String relationType;

        public ContactWrapper(Contact contact, String relationType) {
            this.contact = contact;
            this.relationType = relationType;
        }
    }
}