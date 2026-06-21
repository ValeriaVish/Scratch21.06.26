@isTest
public class MislakaFlowControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testSendDataToMislaka_FinanceConsult() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create test Finance_Consult__c record
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);
                financeConsult.First_Name__c = 'Joe';
                financeConsult.Last_Name__c = 'Doe';
                financeConsult.ProFin__National_ID_VAT_Number__c = '3213215';
                insert financeConsult;

                // Prepare input for Flow
                MislakaFlowController.SendToMislakaInput input = new MislakaFlowController.SendToMislakaInput();
                input.recordId = financeConsult.Id;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                mockHttpCallout.success = true; // or mockHttpCallout.fail = true if testing failure
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                Test.startTest();
                MislakaFlowController.sendDataToMislakaFlow(
                    new List<MislakaFlowController.SendToMislakaInput>{ input }
                );
                Test.stopTest();

                // Assert the status changed
                Finance_Consult__c updated = [
                    SELECT Mislaka_Data_Status__c
                    FROM Finance_Consult__c
                    WHERE Id = :financeConsult.Id
                ];
                System.assertEquals('Pending', updated.Mislaka_Data_Status__c);
            }
        }
    }

    @isTest
    static void testSendDataToMislaka_Contact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create test Contact record
                Account acc = new Account();
                acc.Name = 'Test Acc';
                insert acc;

                Contact contact = new Contact();
                contact.FirstName = 'Joe';
                contact.LastName = 'Doe';
                contact.Birthdate = date.newinstance(1995, 2, 17);
                contact.ID_Issue_Date__c = date.newinstance(2015, 3, 21);
                contact.MailingStreet = 'tt-street';
                contact.MailingCity = 'Tel Aviv';
                contact.MailingPostalCode = '2400';
                contact.Household__c = acc.Id;
                contact.National_ID__c = '35135411';
                insert contact;

                // Prepare input for Flow
                MislakaFlowController.SendToMislakaInput input = new MislakaFlowController.SendToMislakaInput();
                input.recordId = contact.Id;

                MockHttpCallout mockHttpCallout = new MockHttpCallout();
                mockHttpCallout.success = true; // or mockHttpCallout.fail = true if testing failure
                Test.setMock(HttpCalloutMock.class, mockHttpCallout);

                Test.startTest();
                MislakaFlowController.sendDataToMislakaFlow(
                    new List<MislakaFlowController.SendToMislakaInput>{ input }
                );
                Test.stopTest();

                // Assert the status changed
                Contact updated = [
                    SELECT Mislaka_Data_Status__c
                    FROM Contact
                    WHERE Id = :contact.Id
                ];
                System.assertEquals('Pending', updated.Mislaka_Data_Status__c);
            }
        }
    }
}