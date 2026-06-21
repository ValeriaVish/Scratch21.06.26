@isTest
class PowerOAttorneyControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }
    @isTest
    static void testGetPowerOfAttorneyDetails() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            // Insurance Companies can only be created by System Administrators (validation rule)
            Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier1 = new Account();
            carrier1.Name = 'AIG';
            carrier1.RecordTypeId = insuranceCompaniesRecordTypeId;
            carrier1.ProFin__Carrier_Email__c = 'carrier@example.com';
            carrier1.ProFin__Mobile_Phone__c = '0600000000';
            carrier1.ProFin__Vat_Number__c = '123456789';
            insert carrier1;

            System.runAs(user) {
                Test.startTest();
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);
                financeConsult.National_ID_VAT_Number__c = '344588333';
                insert financeConsult;

                ContentVersion powerOfAttorneyDocument1 = new ContentVersion();
                powerOfAttorneyDocument1.Title = 'Test';
                powerOfAttorneyDocument1.PathOnClient = 'test';
                powerOfAttorneyDocument1.VersionData = EncodingUtil.base64Decode(
                    'Power of attorney document content 1'
                );
                insert powerOfAttorneyDocument1;

                Id signingDocumentRecordTypeId = SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
                    .get('Signing_Documents')
                    .getRecordTypeId();

                Request_Log__c requestLog1 = new Request_Log__c();
                requestLog1.Name = 'test';
                requestLog1.Signing_Document_Status__c = 'Signed';
                requestLog1.Power_Of_Attorney_Type__c = '2';
                requestLog1.Document_ID__c = powerOfAttorneyDocument1.ContentDocumentId;
                requestLog1.RecordTypeId = signingDocumentRecordTypeId;
                requestLog1.Carrier__c = carrier1.Id;
                requestLog1.Potential_Policy__c = financeConsult.Id;
                insert requestLog1;

                List<Request_Log__c> requestLogs = PowerOAttorneyController.getPowerOfAttorneyDetails(
                    financeConsult.Id
                );

                Assert.areEqual(
                    1,
                    requestLogs.size(),
                    'Only one request log of record type signing document should be retured'
                );
                Test.stopTest();
            }

        }
    }
}