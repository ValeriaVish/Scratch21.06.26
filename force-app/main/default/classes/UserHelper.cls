public with sharing class UserHelper {
    @AuraEnabled(cacheable=true)
    public static Boolean isPortalUser(Id userId) {
        List<User> users = [SELECT UserType FROM User WHERE Id = :userId];
        if (users.isEmpty()) {
            return true;
        }
        User user = users[0];
        System.Debug('user: ' + user);
        System.Debug('user.UserType: ' + user.UserType);
        return user.UserType == 'CustomerPortal' ||
            user.UserType == 'PowerPartner' ||
            user.UserType == 'CSPLitePortal' ||
            user.UserType == 'PartnerCommunity' ||
            user.UserType == 'CustomerCommunity' ||
            user.UserType == 'Guest';
    }

    @AuraEnabled(cacheable=true)
    public static Boolean isMislakaAuthorized() {
        User u = [
            SELECT ProFin__Mislaka_Authorized__c
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
        return u.ProFin__Mislaka_Authorized__c;
    }

    @AuraEnabled(cacheable=true)
    public static Boolean isHarHabituchAuthorized() {
        User u = [
            SELECT ProFin__Har_Habituch_Authorized__c
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
        return u.ProFin__Har_Habituch_Authorized__c;
    }
}