@isTest
public class ContactSummeryReportControllerTest {
    @isTest
    public static void testGetContactRecordTypes() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(user) {
            Contact testContact = new Contact(
                FirstName = 'John',
                LastName = 'Doe',
                ProFin__National_ID__c = '123456789',
                ProFin__Gender__c = '1',
                Birthdate = Date.newInstance(1990, 1, 1),
                ProFin__Contact_Date__c = Date.today(),
                ProFin__Communication_Methods_For_Services__c = 'Email Post',
                Email = 'john.doe@example.com',
                ProFin__Mobile__c = '1234567890',
                ProFin__Mailing_Address__c = '123 Main St',
                ProFin__Marital_Status__c = '1'
            );
            insert testContact;

            Test.startTest();
            List<Map<String, String>> result = ContactSummeryReportController.getContactRecordTypes(
                testContact.Id
            );
            Test.stopTest();

            // Validate record types returned
            System.assert(
                result.size() > 0,
                'At least one record type should be returned'
            );
            Boolean hasCurrentRecordType = false;
            for (Map<String, String> rec : result) {
                if (rec.containsKey('currentRecordType')) {
                    hasCurrentRecordType = true;
                }
            }
            System.assert(
                hasCurrentRecordType,
                'Current record type must be identified'
            );
        }
    }

    @isTest
    public static void testGetStatusFullCoverage() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(user) {
            Contact testContact = new Contact(
                FirstName = 'John',
                LastName = 'Doe'
            );
            insert testContact;

            // Create required RecordTypes
            Id mislakaPwRecordTypeId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();
            Id harHabituchPwRecordTypeId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habitoh')
                .getRecordTypeId();
            Id mislakaRecordTypeId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();
            Id harHabituchRecordTypeId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habituch')
                .getRecordTypeId();
            Id pratRecordTypeId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Prat')
                .getRecordTypeId();

            // Create Load Identifiers
            insert new Load_Identifier__c(
                RecordTypeId = mislakaRecordTypeId,
                Insured_Person__c = testContact.Id,
                Load_Status__c = 'Completed'
            );

            insert new Load_Identifier__c(
                RecordTypeId = harHabituchRecordTypeId,
                Insured_Person__c = testContact.Id,
                Load_Status__c = 'Processing'
            );

            insert new Load_Identifier__c(
                RecordTypeId = pratRecordTypeId,
                Insured_Person__c = testContact.Id,
                Load_Status__c = 'Waiting For Data'
            );

            // Create Request Logs
            insert new Request_Log__c(
                RecordTypeId = mislakaPwRecordTypeId,
                Insured_Person__c = testContact.Id,
                Power_Of_Attorney_Type__c = '3',
                Signature_date__c = Date.today()
            );

            insert new Request_Log__c(
                RecordTypeId = harHabituchPwRecordTypeId,
                Insured_Person__c = testContact.Id,
                Power_Of_Attorney_Type__c = '4',
                Signature_date__c = Date.today()
            );

            // ==================
            // Test getStatus()
            // ==================
            Test.startTest();
            Map<String, Object> result = ContactSummeryReportController.getStatus(
                testContact.Id
            );
            Test.stopTest();

            System.debug(result);

            // Check returned structure
            System.assertEquals(
                true,
                result.containsKey('Mislaka'),
                'Should contain Mislaka section'
            );
            System.assertEquals(
                true,
                result.containsKey('Har_Habituch'),
                'Should contain Har_Habituch section'
            );
            System.assertEquals(
                true,
                result.containsKey('Prat'),
                'Should contain Prat section'
            );

            // Validate values inside
            Map<String, String> mislakaMap = (Map<String, String>) result.get(
                'Mislaka'
            );
            System.assertEquals('Completed', mislakaMap.get('status'));
            System.assertNotEquals('', mislakaMap.get('pw'));

            Map<String, String> harHabituchMap = (Map<String, String>) result.get(
                'Har_Habituch'
            );
            System.assertEquals('Processing', harHabituchMap.get('status'));
            System.assertNotEquals('', harHabituchMap.get('pw'));

            Map<String, String> pratMap = (Map<String, String>) result.get(
                'Prat'
            );
            System.assertEquals('Waiting For Data', pratMap.get('status'));
        }
    }
}