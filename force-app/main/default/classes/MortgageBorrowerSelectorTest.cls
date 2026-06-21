@isTest
private class MortgageBorrowerSelectorTest {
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
                Mortgage_borrower_family_member__c mb = new Mortgage_borrower_family_member__c();
                mb.Name_Of_borrower_family_member__c = '';
                mb.ID_Number__c = '123478SF';
                mb.ID_Issue_Date__c = Date.today().addYears(-5);
                mb.Gender__c = '1';
                mb.Phone__c = '+1234456789';
                mb.Birthdate__c = Date.today().addYears(-27);
                mb.Marital_Status__c = '1';
                mb.Email__c = 'test@mail.com';
                mb.Number_Of_Children__c = 6;
                mb.First_Name__c = 'Test';
                mb.Last_Name__c = 'Name';
                mb.Mortgage_Consult__c = mc.Id;
                insert mb;
            }
        }
    }

    @isTest
    static void tesGetBorrowersByConsultId() {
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
                IMortgageBorrowerSelector sel = new MortgageBorrowerSelector();
                sel.getBorrowersByConsultId(mc.Id);
            }
        }
    }
}