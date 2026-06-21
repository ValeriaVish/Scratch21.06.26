@isTest
private class MortgageEmploymentSelectorTest {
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
                Mortgage_employment_income__c employment = new Mortgage_employment_income__c();
                employment.Name = 'Test Employment';
                employment.Employer__c = 'Test Employer';
                employment.Role__c = 'Facility Manager';
                employment.Monthly_Net_income__c = 6900;
                employment.Start_Work_Date__c = Date.today().addDays(-200);
                employment.Mortgage_Consult__c = mc.Id;
                employment.RecordTypeId = Mortgage_employment_income__c.SobjectType.getDescribe()
                    .getRecordTypeInfosByDeveloperName()
                    .get('Additional_Income')
                    .getRecordTypeId();
                insert employment;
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
                IMortgageEmploymentSelector sel = new MortgageEmploymentSelector();
                sel.getEmploymentsByConsultId(mc.Id);
            }
        }
    }
}