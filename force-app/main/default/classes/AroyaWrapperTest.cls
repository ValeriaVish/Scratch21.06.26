@isTest
public class AroyaWrapperTest {
    @testSetup
    static void setupTestData() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Creating test data for Life_Policy__c
                Life_Policy__c policy = new Life_Policy__c(
                    Name = 'Test Policy',
                    Policy_Number__c = '12345'
                );
                insert policy;

                // Creating test data for Load_Identifier__c
                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'Test Log'
                );
                insert log;
            }
        }
    }

    @isTest
    static void testGetPolicy_Found() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Life_Policy__c policy = AroyaWrapper.getPolicy('12345');
                Test.stopTest();

                System.assertNotEquals(policy, null, 'Policy should be found');
                System.assertEquals(
                    '12345',
                    policy.Policy_Number__c,
                    'Policy number should match'
                );
            }
        }
    }

    @isTest
    static void testGetPolicy_NotFound() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Life_Policy__c policy = AroyaWrapper.getPolicy('99999');
                Test.stopTest();

                System.assertEquals(policy, null, 'Policy should not be found');
            }
        }
    }

    @isTest
    static void testGetPolicy_NullInput() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Life_Policy__c policy = AroyaWrapper.getPolicy(null);
                Test.stopTest();

                System.assertEquals(
                    policy,
                    null,
                    'Policy should not be found for null input'
                );
            }
        }
    }

    @isTest
    static void testGetLog_Found() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Load_Identifier__c log = AroyaWrapper.getLog('a1B2C3D4E5F');
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testGetLog_NotFound() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Load_Identifier__c log = AroyaWrapper.getLog('ZZZZZZ');
                Test.stopTest();

                System.assertEquals(log, null, 'Log should not be found');
            }
        }
    }

    @isTest
    static void testGetLog_NullInput() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                Load_Identifier__c log = AroyaWrapper.getLog(null);
                Test.stopTest();

                System.assertEquals(
                    log,
                    null,
                    'Log should not be found for null input'
                );
            }
        }
    }

    @isTest
    static void testBalancePayload() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                AroyaWrapper.BalancePayload payload = new AroyaWrapper.BalancePayload();
                payload.loadId = 'testLoadId';

                System.assertEquals(
                    'testLoadId',
                    payload.loadId,
                    'LoadId should match'
                );
            }
        }
    }

    @isTest
    static void testInsightPayload() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                AroyaWrapper.InsightPayload insight = new AroyaWrapper.InsightPayload();
                insight.recordId = 'lead.Id';
                List<AroyaWrapper.Policy> policies = new List<AroyaWrapper.Policy>();
                List<AroyaWrapper.Addition> additions = new List<AroyaWrapper.Addition>();

                AroyaWrapper.Policy policy1 = new AroyaWrapper.Policy();
                policy1.policy_number = '2099554087';
                policy1.recommendation = new List<String>{
                    'המלצה ב ל1',
                    'המלצה א ל1'
                };
                policy1.saving = 152;

                AroyaWrapper.Policy policy2 = new AroyaWrapper.Policy();
                policy2.policy_number = '1554152';
                policy2.recommendation = new List<String>{
                    'המלצה ב ל2',
                    'המלצה א ל2'
                };
                policy2.saving = 1255;

                AroyaWrapper.Addition addition1 = new AroyaWrapper.Addition();
                addition1.product_name = 'קרן פנסיה';
                addition1.recommendation = 'המלצה נוספת1';
                addition1.annualy_fee = 152;

                AroyaWrapper.Addition addition2 = new AroyaWrapper.Addition();
                addition1.product_name = 'קרן השתלמות';
                addition1.recommendation = 'המלצה נוספת2';
                addition1.annualy_fee = 152;
                policies.add(policy1);
                policies.add(policy1);
                additions.add(addition1);
                additions.add(addition2);
                insight.policies = policies;
                insight.additions = additions;
            }
        }
    }
}