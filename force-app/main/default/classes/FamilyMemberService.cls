public with sharing class FamilyMemberService {
    public List<Family_Member__c> getFamilyMembersOfLead(String parentId) {
        List<Family_Member__c> familyMembers = [
            SELECT
                Id,
                Name,
                toLabel(Relation_Type__c),
                Age__c,
                Phone__c,
                National_ID__c,
                Family_Member__c,
                Lead__c
            FROM Family_Member__c
            WHERE Family_Member__c = :parentId OR Lead__c = :parentId
            WITH USER_MODE
        ];
        return familyMembers;
    }

    public List<Family_Member__c> getFamilyMembersOfContact(String parentId) {
        List<Family_Member__c> familyMembers = [
            SELECT
                Id,
                Name,
                toLabel(Relation_Type__c),
                Age__c,
                Phone__c,
                National_ID__c,
                Client__c,
                Client_Family_Member__c
            FROM Family_Member__c
            WHERE Client__c = :parentId OR Client_Family_Member__c = :parentId
            WITH USER_MODE
        ];
        return familyMembers;
    }
}