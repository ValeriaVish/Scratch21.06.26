@isTest
private class InsightsPayloadTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testInsightsPayloadDeserialization() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Sample JSON that matches the expected structure
                String sampleJson =
                    '{' +
                    '"policies": [' +
                    '{' +
                    '"policy_number": "205666027",' +
                    '"recommendation": [' +
                    '"1. דמי הניהול מהפקדה (1%) ודמי ניהול מהצבירה (0.1%) נחשבים סבירים",' +
                    '"2. תשואת הקרן נמוכה – שקול מעבר למסלול תשואתי יותר."' +
                    '],' +
                    '"saving": 4000' +
                    '},' +
                    '{' +
                    '"policy_number": "1045243",' +
                    '"recommendation": [' +
                    '"1. דמי הניהול מהצבירה גבוהים – מומלץ לבדוק חלופה."' +
                    '],' +
                    '"saving": 1200' +
                    '}' +
                    '],' +
                    '"additions": [' +
                    '{' +
                    '"product_name": "קרן פנסיה משלימה",' +
                    '"recommendation": "תגדיל את הקצבה בגיל פרישה",' +
                    '"annualy_fee": 500' +
                    '},' +
                    '{' +
                    '"product_name": "קופת גמל להשקעה",' +
                    '"recommendation": "חיסכון נזיל עם דחיית מס",' +
                    '"annualy_fee": 400' +
                    '}' +
                    ']' +
                    '}';

                // Call the deserialization method
                InsightsPayload payload = InsightsPayload.fromJson(sampleJson);

                // Assertions
                System.assertNotEquals(null, payload);
                System.assertEquals(
                    2,
                    payload.policies.size(),
                    'There should be 2 policy recommendations'
                );
                System.assertEquals(
                    2,
                    payload.additions.size(),
                    'There should be 2 additional product suggestions'
                );

                // Validate first policy
                InsightsPayload.PolicyRecommendation firstPolicy = payload.policies[0];
                System.assertEquals('205666027', firstPolicy.policy_number);
                System.assertEquals(2, firstPolicy.recommendation.size());
                System.assertEquals(4000, firstPolicy.saving);

                // Validate second addition
                InsightsPayload.AdditionalProduct secondAdd = payload.additions[1];
                System.assertEquals('קופת גמל להשקעה', secondAdd.product_name);
            }
        }
    }
}