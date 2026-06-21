@isTest
class ContactControllerTest {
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
                // Create main contact
                Contact contact = new Contact(
                    LastName = 'Doe',
                    Phone = '123456789'
                );
                insert contact;

                // Create related contact
                Contact relatedContact = new Contact(
                    LastName = 'Smith',
                    Phone = '987654321'
                );
                insert relatedContact;

                // Case 1: Client__c points to relatedContact
                insert new Family_Member__c(
                    Client__c = relatedContact.Id,
                    Client_Family_Member__c = contact.Id,
                    ProFin__Last_Name__c = 'last name',
                    Relation_Type__c = 'Sibling',
                    Phone__c = '987654321'
                );

                // Case 2: Client_Family_Member__c points to relatedContact
                insert new Family_Member__c(
                    Client__c = contact.Id,
                    Client_Family_Member__c = relatedContact.Id,
                    ProFin__Last_Name__c = 'last name',
                    Relation_Type__c = 'Spouse',
                    Phone__c = '987654321'
                );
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
                Contact contact = [
                    SELECT Id
                    FROM Contact
                    WHERE LastName = 'Doe'
                    LIMIT 1
                ];

                Test.startTest();
                List<ContactController.ContactWrapper> result = ContactController.getRelatedContacts(
                    contact.Id
                );
                Test.stopTest();

                System.assertEquals(
                    1,
                    result.size(),
                    'Should return only one related contact'
                );

                ContactController.ContactWrapper cw = result[0];
                System.assert(
                    cw.relationType == 'Spouse' || cw.relationType == 'Sibling',
                    'Relation type should be Spouse or Sibling'
                );
                System.assertEquals(
                    '987654321',
                    cw.contact.Phone,
                    'The related contact phone should match'
                );
            }
        }
    }
}