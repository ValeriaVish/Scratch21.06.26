@isTest
class SendDataToInsuranceCompaniesTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }
    @isTest
    static void testSendDataToInsuranceCompanies() {
        Id accountRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        /*        InsuranceCompaniesQueueable.insuranceCompanies = new List<Account>{
            new Account(
                Name = 'AIG',
                ProFin__Carrier_Email__c = 'test1@gmail.com',
                RecordTypeId = accountRecordTypeId
            ),
            new Account(
                Name = 'הפול',
                ProFin__Carrier_Email__c = 'test2@gmail.com',
                RecordTypeId = accountRecordTypeId
            )
        };*/

        Finance_Consult__c financeConsult = new Finance_Consult__c();
        financeConsult.Name = 'TEST';
        financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
        financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);
        financeConsult.National_ID_VAT_Number__c = '344588333';
        insert financeConsult;

        Id recordTypeId = SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Har_Habitoh')
            .getRecordTypeId();

        List<Request_Log__c> harHabitohRecords = new List<Request_Log__c>();
        harHabitohRecords.add(
            new Request_Log__c(
                Potential_Policy__c = financeConsult.Id,
                Insurance_Company__c = 'AIG',
                Potential_National_ID_Vat_Number__c = financeConsult.National_ID_VAT_Number__c,
                RecordTypeId = recordTypeId
            )
        );
        harHabitohRecords.add(
            new Request_Log__c(
                Potential_Policy__c = financeConsult.Id,
                Insurance_Company__c = 'הפול',
                Potential_National_ID_Vat_Number__c = financeConsult.National_ID_VAT_Number__c,
                RecordTypeId = recordTypeId
            )
        );

        insert harHabitohRecords;

        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                Test.startTest();
                SendDataToInsuranceCompanies.sendDataToInsuranceCompanies(
                    financeConsult.Id
                );
                Test.stopTest();

                List<Finance_Consult__c> financeConsults = [
                    SELECT Id, Insurance_Companies_Data_Status__c
                    FROM Finance_Consult__c
                ];

                Assert.areEqual(
                    'Pending',
                    financeConsults[0].Insurance_Companies_Data_Status__c,
                    'Status should be pending'
                );
            }
        }
    }
}