@isTest
private class AroyaControllerTest {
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
                // Create test data for Contact
                Account carrier = new Account(Name = 'Test Carrier');
                insert carrier;

                Contact testContact = new Contact(
                    FirstName = 'Test',
                    LastName = 'Contact',
                    AccountId = carrier.Id
                );
                insert testContact;

                // Create a Life_Policy__c record
                Life_Policy__c policy = new Life_Policy__c(
                    Name = 'Test Policy'
                );
                insert policy;

                ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c(
                    Name = 'Test Load Identifier'
                );
                insert loadIdentifier;
            }
        }
    }

    @isTest
    static void testExecute_WithFullValidData() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            System.assert(false, 'No test user found!');
            return;
        }

        User user = users[0];

        System.runAs(user) {
            // Create Load_Identifier__c record
            Load_Identifier__c log = new Load_Identifier__c(Name = 'Test Load');
            insert log;

            // Create Life_Policy__c record
            Life_Policy__c policy = new Life_Policy__c(
                Name = 'Test Policy',
                Policy_Number__c = '2099554087'
            );
            insert policy;

            // Create BalancePayload
            AroyaWrapper.BalancePayload balance = new AroyaWrapper.BalancePayload();
            balance.loadId = log.Id;

            // Mock balance data
            balance.Zikna = '752';
            balance.Alman = '3340';
            balance.Yeled = '2227';
            balance.Haim = null;
            balance.Mashkanta = null;
            balance.Kosher = '9825';

            Test.startTest();
            AroyaController controller = new AroyaController(balance, null);
            controller.execute(null);
            Test.stopTest();

            // Validate inserted balance record
            List<AroyaBalance__c> balances = [SELECT Id FROM AroyaBalance__c];
            System.assertEquals(
                1,
                balances.size(),
                'Expected one AroyaBalance__c record.'
            );
        }
    }

    @isTest
    static void testExecute_InsightWithFullValidData() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            System.assert(false, 'No test user found!');
            return;
        }

        User user = users[0];

        System.runAs(user) {
            // Create Life_Policy__c record
            Finance_Consult__c lead = new Finance_Consult__c(
                Name = 'Test lead',
                First_Name__c = 'Test',
                Last_Name__c = 'lead',
                National_ID_Vat_Number__c = '2099554087'
            );
            insert lead;

            Life_Policy__c policy = new Life_Policy__c(
                Name = 'Test Policy',
                Policy_Number__c = '2099554087',
                Potential__c = lead.Id
            );
            insert policy;

            // Create BalancePayload
            AroyaWrapper.InsightPayload insight = new AroyaWrapper.InsightPayload();
            insight.recordId = lead.Id;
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

            Test.startTest();
            AroyaController controller = new AroyaController(null, insight);
            controller.execute(null);
            Test.stopTest();

            // Validate inserted balance record
            List<Insight__c> insights = [SELECT Id FROM Insight__c];
            System.assertEquals(
                3,
                insights.size(),
                'Expected one Insight__c record.'
            );
        }
    }

    @isTest
    static void testExecute_InsightWithNoRecordId() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Mock BalancePayload with invalid loadId
                AroyaWrapper.InsightPayload insight = new AroyaWrapper.InsightPayload();
                insight.recordId = 'Invalid Log';

                Test.startTest();
                AroyaController controller = new AroyaController(null, insight);
                controller.execute(null);
                Test.stopTest();

                // Verify no records were created
                System.assertEquals(0, [SELECT COUNT() FROM Insight__c]);
            }
        }
    }

    @isTest
    static void testExecute_WithNoLog() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Mock BalancePayload with invalid loadId
                AroyaWrapper.BalancePayload balance = new AroyaWrapper.BalancePayload();
                balance.loadId = 'Invalid Log';

                Test.startTest();
                AroyaController controller = new AroyaController(balance, null);
                controller.execute(null);
                Test.stopTest();

                // Verify no records were created
                System.assertEquals(0, [SELECT COUNT() FROM AroyaBalance__c]);
                System.assertEquals(0, [SELECT COUNT() FROM AroyaInsight__c]);
            }
        }
    }

    @isTest
    static void testHandleBalance_WithNullBalance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Load_Identifier__c log = [
                    SELECT Id
                    FROM Load_Identifier__c
                    LIMIT 1
                ];
                AroyaWrapper.BalancePayload balance = new AroyaWrapper.BalancePayload();

                AroyaController controller = new AroyaController(balance, null);
                controller.execute(null);

                System.assertEquals(0, [SELECT COUNT() FROM AroyaBalance__c]);
            }
        }
    }
}