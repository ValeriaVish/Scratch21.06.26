/**
 * Apex controller for SF-RAG LWC component.
 * Provides the current user's session info for API authentication.
 * The session ID acts as an access token — Salesforce enforces
 * all permissions (FLS, sharing, CRUD) automatically.
 */
public with sharing class SfRagAuthController {
    @AuraEnabled(cacheable=false)
    public static SessionInfo getSessionInfo() {
        SessionInfo info = new SessionInfo();
        info.sessionId = UserInfo.getSessionId();
        info.instanceUrl = URL.getOrgDomainUrl().toExternalForm();
        info.userId = UserInfo.getUserId();
        info.userName = UserInfo.getName();
        info.userEmail = UserInfo.getUserEmail();
        info.profileName = [
            SELECT Name
            FROM Profile
            WHERE Id = :UserInfo.getProfileId()
            LIMIT 1
        ]
        .Name;
        return info;
    }

    public class SessionInfo {
        @AuraEnabled
        public String sessionId;
        @AuraEnabled
        public String instanceUrl;
        @AuraEnabled
        public String userId;
        @AuraEnabled
        public String userName;
        @AuraEnabled
        public String userEmail;
        @AuraEnabled
        public String profileName;
    }
}