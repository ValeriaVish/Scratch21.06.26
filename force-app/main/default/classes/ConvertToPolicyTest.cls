@isTest
class ConvertToPolicyTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testConvertApplicationToPolicy() {
        Id recordTypeId = SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
            .get('General')
            .getRecordTypeId();

        Id InsuranceCompaniesAccountRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        Account InsuranceCompany = new Account(
            Name = 'InsuranceCompany',
            RecordTypeId = InsuranceCompaniesAccountRecordTypeId,
            ProFin__Carrier_Email__c = 'carrier@example.com',
            ProFin__Mobile_Phone__c = '0600000000',
            ProFin__Vat_Number__c = 'VAT123456'
        );
        insert InsuranceCompany;

        Finance_Consult__c financeConsult = new Finance_Consult__c();
        financeConsult.Last_Name__c = 'FC';
        financeConsult.RecordTypeId = recordTypeId;
        insert financeConsult;

        Life_Application__c lifeApplication = new Life_Application__c();
        lifeApplication.Name = 'Life Application';
        lifeApplication.Lead__c = financeConsult.Id;
        lifeApplication.ProFin__Insurance_Company__c = InsuranceCompany.id;
        lifeApplication.ProFin__Operation_Action_Type__c = 'New';
        insert lifeApplication;

        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                ConvertToPolicy.convertApplicationToPolicy(
                    new List<String>{ lifeApplication.Id }
                );

                Assert.isNull(
                    lifeApplication.Policy__c,
                    'Policy should be null before conversion'
                );

                List<Life_Application__c> lifeApplications = [
                    SELECT Id, Policy__c
                    FROM Life_Application__c
                ];

                Assert.isNotNull(
                    lifeApplications[0].Policy__c,
                    'Policy should not be null after conversion'
                );
            }

        }
    }
}