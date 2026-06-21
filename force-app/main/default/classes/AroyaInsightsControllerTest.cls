@isTest
public class AroyaInsightsControllerTest {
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
                // Create a test Contact
                Contact testContact = new Contact(
                    LastName = 'Test',
                    FirstName = 'Contact'
                );
                insert testContact;

                ProFin__Finance_Consult__c testFinance = new ProFin__Finance_Consult__c(
                    ProFin__Last_Name__c = 'Test',
                    ProFin__First_Name__c = 'Finance'
                );
                insert testFinance;

                // Create a test ProFin__AroyaInsight__c record associated with the test Contact
                ProFin__AroyaInsight__c testInsight = new ProFin__AroyaInsight__c(
                    ProFin__Finance_Consult__c = testFinance.Id,
                    ProFin__Insured_Person__c = testContact.Id,
                    ProFin__Benefit__c = 25000,
                    /*ProFin__Carrier__c = 'Insurance Co.',*/
                    ProFin__Policy_Number__c = 'POL12345',
                    ProFin__Product_Type__c = 'Term Life',
                    ProFin__Policy_Status__c = 'Active',
                    ProFin__Policy_Type__c = 'Individual',
                    ProFin__Insight_Text__c = 'This is a test insight'
                );
                insert testInsight;
            }
        }
    }

    @isTest
    static void testGetInsightsData() {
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
                // Retrieve the test Contact created in testSetup
                Contact testContact = [SELECT Id FROM Contact LIMIT 1];

                // Call the method under test
                List<ProFin__AroyaInsight__c> result = AroyaInsightsController.getInsightsData(
                    testContact.Id
                );
                System.Debug(result);
                // Verify the results
                Assert.areNotEqual(
                    0,
                    result.size(),
                    'The result list should not be empty'
                );
                Assert.areEqual(
                    1,
                    result.size(),
                    'The result list should contain one record'
                );

                ProFin__AroyaInsight__c retrievedInsight = result[0];

                // Assert the field values
                Assert.areEqual(
                    25000,
                    retrievedInsight.ProFin__Benefit__c,
                    'Unexpected Benefit value'
                );
                Assert.areEqual(
                    'POL12345',
                    retrievedInsight.ProFin__Policy_Number__c,
                    'Unexpected Policy Number value'
                );
                Assert.areEqual(
                    'Term Life',
                    retrievedInsight.ProFin__Product_Type__c,
                    'Unexpected Product Type value'
                );
                Assert.areEqual(
                    'Active',
                    retrievedInsight.ProFin__Policy_Status__c,
                    'Unexpected Policy Status value'
                );
                Assert.areEqual(
                    'Individual',
                    retrievedInsight.ProFin__Policy_Type__c,
                    'Unexpected Policy Type value'
                );
                Assert.areEqual(
                    'This is a test insight',
                    retrievedInsight.ProFin__Insight_Text__c,
                    'Unexpected Insight Text value'
                );
            }
        }
    }

    @isTest
    static void testGetFinanceInsightsData() {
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
                ProFin__Finance_Consult__c testFinance = [
                    SELECT Id
                    FROM ProFin__Finance_Consult__c
                    LIMIT 1
                ];
                System.Debug(testFinance);
                // Call the method under test
                List<ProFin__AroyaInsight__c> result = AroyaInsightsController.getFinanceInsightsData(
                    testFinance.Id
                );
                System.Debug('result' + result);
                // Verify the results
                Assert.areNotEqual(
                    0,
                    result.size(),
                    'The result list should not be empty'
                );
                Assert.areEqual(
                    1,
                    result.size(),
                    'The result list should contain one record'
                );

                ProFin__AroyaInsight__c retrievedInsight = result[0];

                // Assert the field values
                Assert.areEqual(
                    25000,
                    retrievedInsight.ProFin__Benefit__c,
                    'Unexpected Benefit value'
                );
                Assert.areEqual(
                    'POL12345',
                    retrievedInsight.ProFin__Policy_Number__c,
                    'Unexpected Policy Number value'
                );
                Assert.areEqual(
                    'Term Life',
                    retrievedInsight.ProFin__Product_Type__c,
                    'Unexpected Product Type value'
                );
                Assert.areEqual(
                    'Active',
                    retrievedInsight.ProFin__Policy_Status__c,
                    'Unexpected Policy Status value'
                );
                Assert.areEqual(
                    'Individual',
                    retrievedInsight.ProFin__Policy_Type__c,
                    'Unexpected Policy Type value'
                );
                Assert.areEqual(
                    'This is a test insight',
                    retrievedInsight.ProFin__Insight_Text__c,
                    'Unexpected Insight Text value'
                );
            }
        }
    }
}