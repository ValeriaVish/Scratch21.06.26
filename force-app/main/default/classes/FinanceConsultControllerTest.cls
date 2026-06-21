@isTest
class FinanceConsultControllerTest {
    @testSetup
    static void setup() {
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
                RecordType generalRecordType = [
                    SELECT id, DeveloperName, sObjectType
                    FROM Recordtype
                    WHERE
                        DEVELOPERNAME = 'General'
                        AND sObjectType = 'ProFin__Finance_Consult__c'
                    LIMIT 1
                ];
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    Last_Name__c = 'Doe',
                    Phone__c = '123456789',
                    recordTypeId = generalRecordType.Id
                );
                insert financeConsult;

                Family_Member__c familyMember = new Family_Member__c(
                    Lead__c = financeConsult.Id,
                    Last_Name__c = 'Smith',
                    Relation_Type__c = 'Sibling',
                    Phone__c = '987654321'
                );

                insert familyMember;
            }
        }
    }

    @isTest
    static void testGetRelatedContacts() {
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
                Finance_Consult__c financeConsult = [
                    SELECT Id
                    FROM Finance_Consult__c
                    WHERE Last_Name__c = 'Doe'
                    LIMIT 1
                ];

                Test.startTest();
                List<FinanceConsultController.FinanceConsultWrapper> result = FinanceConsultController.getRelatedFinanceConsults(
                    financeConsult.Id
                );
                Test.stopTest();

                Assert.areEqual(
                    1,
                    result.size(),
                    'The result returned should be 1'
                );
                Assert.areEqual(
                    'Sibling',
                    result[0].relationType,
                    'The relation type is not \'Sibling\''
                );
                Assert.areEqual(
                    '987654321',
                    result[0].financeConsult.Phone__c,
                    'The Phone of the Finance Consult returned is not \'987654321\''
                );
            }
        }
    }
}