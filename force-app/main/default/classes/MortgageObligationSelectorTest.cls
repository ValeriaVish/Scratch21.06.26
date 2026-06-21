@isTest
private class MortgageObligationSelectorTest {
    @TestSetup
    static void makeData() {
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
                Id bankRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                    .get('Bank')
                    .getRecordTypeId();

                Account testAcc = new Account(
                    Name = 'Account Test 1',
                    RecordTypeId = bankRecordTypeId
                );
                insert testAcc;
                MortgageConsultTriggerhandler.ByPassTrigger = true;
                Mortgage_Consult__c mc = new Mortgage_Consult__c();
                mc.Contract_Price__c = 800;
                mc.Deal_Type__c = 'Recycle';
                mc.Phone__c = '+1234567890';
                mc.Mortgage_Asset_City__c = 'Tel Haviv';
                mc.Mortgage_Sum_Needed__c = 500;
                mc.Email__c = 'test@email.com';
                mc.Recycle_Current_Bank__c = testAcc.Id;
                insert mc;
                Mortgage_an_existing_obligation__c obli = new Mortgage_an_existing_obligation__c();
                obli.Obligation_Type__c = 'Loan';
                obli.Description__c = 'Test Description';
                obli.Balance_Sum__c = 800;
                obli.Monthly_Payment__c = 54 * 0.234;
                obli.Mortgage_Consult__c = mc.Id;
                obli.Loan_Bank_As_Account__c = testAcc.Id;
                obli.Obligation_Period__c = 'More than a year and a half';
                obli.End_Date__c = Date.today().addYears(2);
                insert obli;
            }

        }
    }

    @isTest
    static void tesGetEmploymentByConsultId() {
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
                Mortgage_Consult__c mc = [
                    SELECT Id
                    FROM Mortgage_Consult__c
                    LIMIT 1
                ];
                IMortgageObligationSelector sel = new MortgageObligationSelector();
                sel.getObligationsByConsultId(mc.Id);
            }
        }
    }
}