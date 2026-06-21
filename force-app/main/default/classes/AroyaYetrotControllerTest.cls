@isTest
public class AroyaYetrotControllerTest {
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

                ProFin__Finance_Consult__c testFinanceWithout = new ProFin__Finance_Consult__c(
                    ProFin__Last_Name__c = 'Test',
                    ProFin__First_Name__c = 'Finance-without'
                );
                insert testFinanceWithout;

                // Create a test ProFin__AroyaBalance__c record associated with the test Contact
                ProFin__AroyaBalance__c testBalance = new ProFin__AroyaBalance__c(
                    ProFin__Insured_Person__c = testContact.Id,
                    ProFin__Finance_Consult__c = testFinance.Id,
                    ProFin__Pension_Cur__c = 100.0,
                    ProFin__Insurance_Cur__c = 200.0,
                    ProFin__Provident_Funds_Cur__c = 300.0,
                    ProFin__Advanced_Study_Cur__c = 400.0,
                    ProFin__Prat_Cur__c = 500.0,
                    ProFin__Total_Cur__c = 1500.0,
                    ProFin__Widower_Cur__c = 600.0,
                    ProFin__Life_Cur__c = 700.0,
                    ProFin__Work_Ability_Cur__c = 800.0,
                    ProFin__Mortgage_Cur__c = 900.0,
                    ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c = 1000.0,
                    ProFin__Cumulative_Forecast_With_Premium_Cur__c = 1100.0,
                    ProFin__Total_Accumulation_Cur__c = 1200.0,
                    ProFin__Child_Cur__c = 1300.0,
                    ProFin__Old_Age_Cur__c = 1400.0,
                    ProFin__Mobility_Opportunity_Cur__c = 1500.0,
                    ProFin__Accumulation_Cur__c = 1600.0
                );
                insert testBalance;
            }
        }
    }
    @isTest
    static void testGetFinanceYetrotDataWithNulls() {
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
                // Create an isolated Finance record for this test
                ProFin__Finance_Consult__c isolatedFinance = new ProFin__Finance_Consult__c(
                    ProFin__Last_Name__c = 'Isolated',
                    ProFin__First_Name__c = 'Finance'
                );
                insert isolatedFinance;

                // Insert balance with null fields
                ProFin__AroyaBalance__c testBalanceWithNulls = new ProFin__AroyaBalance__c(
                    ProFin__Finance_Consult__c = isolatedFinance.Id
                );
                insert testBalanceWithNulls;

                List<ProFin__AroyaBalance__c> result = AroyaYetrotController.getFinanceYetrotData(
                    isolatedFinance.Id
                );
                System.assertEquals(
                    1,
                    result.size(),
                    'Should return one record with nulls converted to 0'
                );

                ProFin__AroyaBalance__c b = result[0];
                System.assertEquals(0, b.ProFin__Pension_Cur__c);
                System.assertEquals(0, b.ProFin__Insurance_Cur__c);
                System.assertEquals(0, b.ProFin__Accumulation_Cur__c);
            }
        }
    }

    @isTest
    static void testGetFinanceYetrotDataEmpty() {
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
                ProFin__Finance_Consult__c emptyFinance = new ProFin__Finance_Consult__c(
                    ProFin__Last_Name__c = 'Empty',
                    ProFin__First_Name__c = 'Finance'
                );
                insert emptyFinance;

                List<ProFin__AroyaBalance__c> result = AroyaYetrotController.getFinanceYetrotData(
                    emptyFinance.Id
                );
                System.assertEquals(
                    0,
                    result.size(),
                    'Should return empty list when no balances exist'
                );
            }
        }
    }

    @isTest
    static void testGetFinanceYetrotData() {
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
                List<ProFin__AroyaBalance__c> result = AroyaYetrotController.getYetrotData(
                    testContact.Id
                );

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

                ProFin__AroyaBalance__c retrievedBalance = result[0];

                // Assert the field values
                Assert.areEqual(
                    100.0,
                    retrievedBalance.ProFin__Pension_Cur__c,
                    'Unexpected Pension value'
                );
                Assert.areEqual(
                    200.0,
                    retrievedBalance.ProFin__Insurance_Cur__c,
                    'Unexpected Insurance value'
                );
                Assert.areEqual(
                    300.0,
                    retrievedBalance.ProFin__Provident_Funds_Cur__c,
                    'Unexpected Provident Funds value'
                );
                Assert.areEqual(
                    400.0,
                    retrievedBalance.ProFin__Advanced_Study_Cur__c,
                    'Unexpected Advanced Study value'
                );
                Assert.areEqual(
                    500.0,
                    retrievedBalance.ProFin__Prat_Cur__c,
                    'Unexpected Prat value'
                );
                Assert.areEqual(
                    1500.0,
                    retrievedBalance.ProFin__Total_Cur__c,
                    'Unexpected Total value'
                );
                Assert.areEqual(
                    600.0,
                    retrievedBalance.ProFin__Widower_Cur__c,
                    'Unexpected Widower value'
                );
                Assert.areEqual(
                    700.0,
                    retrievedBalance.ProFin__Life_Cur__c,
                    'Unexpected Life value'
                );
                Assert.areEqual(
                    800.0,
                    retrievedBalance.ProFin__Work_Ability_Cur__c,
                    'Unexpected Work Ability value'
                );
                Assert.areEqual(
                    900.0,
                    retrievedBalance.ProFin__Mortgage_Cur__c,
                    'Unexpected Mortgage value'
                );
                Assert.areEqual(
                    1000.0,
                    retrievedBalance.ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c,
                    'Unexpected Capital Accumulation Forecast Without Premium value'
                );
                Assert.areEqual(
                    1100.0,
                    retrievedBalance.ProFin__Cumulative_Forecast_With_Premium_Cur__c,
                    'Unexpected Cumulative Forecast With Premium value'
                );
                Assert.areEqual(
                    1200.0,
                    retrievedBalance.ProFin__Total_Accumulation_Cur__c,
                    'Unexpected Total Accumulation value'
                );
                Assert.areEqual(
                    1300.0,
                    retrievedBalance.ProFin__Child_Cur__c,
                    'Unexpected Child value'
                );
                Assert.areEqual(
                    1400.0,
                    retrievedBalance.ProFin__Old_Age_Cur__c,
                    'Unexpected Old Age value'
                );
                Assert.areEqual(
                    1500.0,
                    retrievedBalance.ProFin__Mobility_Opportunity_Cur__c,
                    'Unexpected Mobility Opportunity value'
                );
                Assert.areEqual(
                    1600.0,
                    retrievedBalance.ProFin__Accumulation_Cur__c,
                    'Unexpected Accumulation value'
                );
            }
        }
    }

    @isTest
    static void testGetYetrotData() {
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

                // Call the method under test
                List<ProFin__AroyaBalance__c> result = AroyaYetrotController.getFinanceYetrotData(
                    testFinance.Id
                );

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

                ProFin__AroyaBalance__c retrievedBalance = result[0];

                // Assert the field values
                Assert.areEqual(
                    100.0,
                    retrievedBalance.ProFin__Pension_Cur__c,
                    'Unexpected Pension value'
                );
                Assert.areEqual(
                    200.0,
                    retrievedBalance.ProFin__Insurance_Cur__c,
                    'Unexpected Insurance value'
                );
                Assert.areEqual(
                    300.0,
                    retrievedBalance.ProFin__Provident_Funds_Cur__c,
                    'Unexpected Provident Funds value'
                );
                Assert.areEqual(
                    400.0,
                    retrievedBalance.ProFin__Advanced_Study_Cur__c,
                    'Unexpected Advanced Study value'
                );
                Assert.areEqual(
                    500.0,
                    retrievedBalance.ProFin__Prat_Cur__c,
                    'Unexpected Prat value'
                );
                Assert.areEqual(
                    1500.0,
                    retrievedBalance.ProFin__Total_Cur__c,
                    'Unexpected Total value'
                );
                Assert.areEqual(
                    600.0,
                    retrievedBalance.ProFin__Widower_Cur__c,
                    'Unexpected Widower value'
                );
                Assert.areEqual(
                    700.0,
                    retrievedBalance.ProFin__Life_Cur__c,
                    'Unexpected Life value'
                );
                Assert.areEqual(
                    800.0,
                    retrievedBalance.ProFin__Work_Ability_Cur__c,
                    'Unexpected Work Ability value'
                );
                Assert.areEqual(
                    900.0,
                    retrievedBalance.ProFin__Mortgage_Cur__c,
                    'Unexpected Mortgage value'
                );
                Assert.areEqual(
                    1000.0,
                    retrievedBalance.ProFin__Capital_Accumulation_Foreca_Wiout_Pr_Cur__c,
                    'Unexpected Capital Accumulation Forecast Without Premium value'
                );
                Assert.areEqual(
                    1100.0,
                    retrievedBalance.ProFin__Cumulative_Forecast_With_Premium_Cur__c,
                    'Unexpected Cumulative Forecast With Premium value'
                );
                Assert.areEqual(
                    1200.0,
                    retrievedBalance.ProFin__Total_Accumulation_Cur__c,
                    'Unexpected Total Accumulation value'
                );
                Assert.areEqual(
                    1300.0,
                    retrievedBalance.ProFin__Child_Cur__c,
                    'Unexpected Child value'
                );
                Assert.areEqual(
                    1400.0,
                    retrievedBalance.ProFin__Old_Age_Cur__c,
                    'Unexpected Old Age value'
                );
                Assert.areEqual(
                    1500.0,
                    retrievedBalance.ProFin__Mobility_Opportunity_Cur__c,
                    'Unexpected Mobility Opportunity value'
                );
                Assert.areEqual(
                    1600.0,
                    retrievedBalance.ProFin__Accumulation_Cur__c,
                    'Unexpected Accumulation value'
                );
            }
        }
    }

    @isTest
    static void testGetYetrotDataEmpty() {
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
                // Create a contact without any related ProFin__AroyaBalance__c
                Contact contactWithoutBalance = new Contact(
                    FirstName = 'Empty',
                    LastName = 'Contact'
                );
                insert contactWithoutBalance;

                List<ProFin__AroyaBalance__c> result = AroyaYetrotController.getYetrotData(
                    contactWithoutBalance.Id
                );

                System.assertEquals(
                    0,
                    result.size(),
                    'Result should be empty when no balances exist'
                );
            }
        }
    }

    @isTest
    static void testGetYetrotDataWithNulls() {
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
                // ✅ Create a NEW contact not used in @testSetup
                Contact newContact = new Contact(
                    FirstName = 'Isolated',
                    LastName = 'Contact'
                );
                insert newContact;

                // Insert balance with nulls linked to the new contact
                ProFin__AroyaBalance__c testBalanceWithNulls = new ProFin__AroyaBalance__c(
                    ProFin__Insured_Person__c = newContact.Id
                );
                insert testBalanceWithNulls;

                // ✅ Now the query will return exactly 1 record
                List<ProFin__AroyaBalance__c> result = AroyaYetrotController.getYetrotData(
                    newContact.Id
                );
                System.assertEquals(
                    1,
                    result.size(),
                    'Should return one record'
                );
            }
        }
    }

    @isTest
    static void testGetYetrotDataNoData() {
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
                ProFin__Finance_Consult__c testFinanceWithout = [
                    SELECT Id
                    FROM ProFin__Finance_Consult__c
                    WHERE ProFin__First_Name__c = 'Finance-without'
                    LIMIT 1
                ];

                // Call the method under test
                List<ProFin__AroyaBalance__c> result = AroyaYetrotController.getFinanceYetrotData(
                    testFinanceWithout.Id
                );

                System.Debug(result);
                // Verify the results
                Assert.areEqual(
                    0,
                    result.size(),
                    'The result list should be empty'
                );
                Assert.areNotEqual(
                    1,
                    result.size(),
                    'The result list should contain one record'
                );
            }
        }
    }
}