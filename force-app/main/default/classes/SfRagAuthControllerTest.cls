@isTest
public class SfRagAuthControllerTest {
    @isTest
    static void test_getSessionInfo_returnsUserData() {
        Test.startTest();
        SfRagAuthController.SessionInfo info = SfRagAuthController.getSessionInfo();
        Test.stopTest();

        System.assertNotEquals(null, info, 'SessionInfo should not be null');
        System.assertEquals(
            UserInfo.getUserId(),
            info.userId,
            'userId should match current user'
        );
        System.assertEquals(
            UserInfo.getName(),
            info.userName,
            'userName should match current user'
        );
        System.assertEquals(
            UserInfo.getUserEmail(),
            info.userEmail,
            'userEmail should match current user'
        );
        System.assertNotEquals(
            null,
            info.instanceUrl,
            'instanceUrl should not be null'
        );
        System.assertNotEquals(
            null,
            info.profileName,
            'profileName should not be null'
        );
    }

    @isTest
    static void test_getSessionInfo_instanceUrlIsValid() {
        Test.startTest();
        SfRagAuthController.SessionInfo info = SfRagAuthController.getSessionInfo();
        Test.stopTest();

        System.assert(
            info.instanceUrl.startsWith('https://'),
            'instanceUrl should start with https://'
        );
    }

    @isTest
    static void test_sessionInfo_innerClass_fields() {
        SfRagAuthController.SessionInfo info = new SfRagAuthController.SessionInfo();
        info.sessionId = 'testSessionId';
        info.instanceUrl = 'https://test.salesforce.com';
        info.userId = 'userId123';
        info.userName = 'Test User';
        info.userEmail = 'test@example.com';
        info.profileName = 'System Administrator';

        System.assertEquals('testSessionId', info.sessionId);
        System.assertEquals('https://test.salesforce.com', info.instanceUrl);
        System.assertEquals('userId123', info.userId);
        System.assertEquals('Test User', info.userName);
        System.assertEquals('test@example.com', info.userEmail);
        System.assertEquals('System Administrator', info.profileName);
    }
}