@IsTest
private class MortgageBankAccountSelectorTest {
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
                Id branchRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                    .get('Branch')
                    .getRecordTypeId();

                Account testAcc = new Account(
                    Name = 'Account Test 1',
                    RecordTypeId = bankRecordTypeId
                );
                insert testAcc;

                Account testAcc2 = new Account(
                    Name = 'Account Test 1',
                    RecordTypeId = bankRecordTypeId,
                    ParentId = testAcc.Id
                );
                insert testAcc2;
                Account testAcc3 = new Account(
                    Name = 'Account Test 1',
                    RecordTypeId = branchRecordTypeId,
                    ParentId = testAcc.Id
                );
                insert testAcc3;

                //MortgageConsultTriggerhandler.ByPassTrigger = true;
                Mortgage_Consult__c mc = new Mortgage_Consult__c();
                mc.Contract_Price__c = 800;
                mc.Deal_Type__c = 'Recycle';
                mc.Phone__c = '+1234567890';
                mc.Mortgage_Asset_City__c = 'Tel Haviv';
                mc.Mortgage_Sum_Needed__c = 500;
                mc.Email__c = 'test@email.com';
                mc.Recycle_Current_Bank__c = testAcc.Id;
                insert mc;

                Mortgage_Bank_Account__c bankAccount = new Mortgage_Bank_Account__c();
                bankAccount.Account_Number__c = 123456789;
                bankAccount.Bank_Account_Owner__c = 'Test BankAccount ';
                bankAccount.Bank_Branch__c = testAcc3.Id;
                bankAccount.Mortgage_Consult__c = mc.Id;
                bankAccount.Bank_Account__c = testAcc.Id;
                insert bankAccount;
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
                IMortgageBankAccountSelector sel = new MortgageBankAccountSelector();
                sel.getBankAccountsByConsultId(mc.Id);
            }
        }
    }
}