@isTest
private class InsightsControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testInsightsControllerExecute() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create required test records
                Contact insured = new Contact(
                    FirstName = 'Test',
                    LastName = 'User'
                );
                insert insured;

                Life_Policy__c policy = new Life_Policy__c(
                    Name = 'Test Policy',
                    Policy_Number__c = '205666027'
                );
                insert policy;

                Load_Identifier__c log = new Load_Identifier__c(
                    Name = 'Test Log',
                    Insured_Person__c = insured.Id
                );
                insert log;

                // Step 2: Setup InsightsPayload
                InsightsPayload.PolicyRecommendation policyRec = new InsightsPayload.PolicyRecommendation();
                policyRec.policy_number = policy.Policy_Number__c;
                policyRec.recommendation = new List<String>{
                    '1. דמי הניהול סבירים אך ניתן לנהל מו״מ.',
                    '2. תשואת הקרן נמוכה מהממוצע.'
                };
                policyRec.saving = 1200;

                InsightsPayload.AdditionalProduct addition = new InsightsPayload.AdditionalProduct();
                addition.product_name = 'קופת גמל להשקעה';
                addition.recommendation = 'אפיק חיסכון נזיל עם יתרונות מס';
                addition.annualy_fee = '400';

                InsightsPayload payload = new InsightsPayload();
                payload.loadId = log.Id;
                payload.policies = new List<InsightsPayload.PolicyRecommendation>{
                    policyRec
                };
                payload.additions = new List<InsightsPayload.AdditionalProduct>{
                    addition
                };

                // Step 4: Run the controller
                Test.startTest();
                InsightsController controller = new InsightsController(payload);
                controller.execute(null);
                Test.stopTest();

                // Step 5: Validate results
                List<AroyaInsight__c> insights = [
                    SELECT Id, Life_Policy__c, main_Text__c
                    FROM AroyaInsight__c
                ];
                System.assertEquals(
                    2,
                    insights.size(),
                    'Should create 2 AroyaInsight__c records'
                );

                Boolean hasPolicyInsight = false;
                Boolean hasAdditionInsight = false;

                for (AroyaInsight__c insight : insights) {
                    if (insight.Life_Policy__c != null)
                        hasPolicyInsight = true;
                    if (insight.Life_Policy__c == null)
                        hasAdditionInsight = true;
                }

                System.assert(
                    hasPolicyInsight,
                    'Expected one policy-related insight'
                );
                System.assert(
                    hasAdditionInsight,
                    'Expected one additional product insight'
                );
            }
        }
    }
}