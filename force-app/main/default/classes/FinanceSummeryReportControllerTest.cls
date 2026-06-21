@isTest
public class FinanceSummeryReportControllerTest {
    // --- Utility: Create User with Permission Set ---
    private static User setupTestUser() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        return [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com'
            LIMIT 1
        ];
    }

    // --- Test #1: Normal flow ---
    @isTest
    static void testGetStatus_withData() {
        User user = setupTestUser();

        System.runAs(user) {
            RecordType generalRt = [
                SELECT Id
                FROM RecordType
                WHERE
                    DeveloperName = 'General'
                    AND sObjectType = 'ProFin__Finance_Consult__c'
                LIMIT 1
            ];
            RecordType signingDocRt = [
                SELECT Id
                FROM RecordType
                WHERE DeveloperName = 'Signing_Documents'
                LIMIT 1
            ];

            ProFin__Finance_Consult__c financeRecord = new ProFin__Finance_Consult__c(
                Name = 'Test Finance Full',
                RecordTypeId = generalRt.Id
            );
            insert financeRecord;

            // Insert request log (matching pw query)
            ProFin__Request_Log__c requestLog = new ProFin__Request_Log__c(
                Name = 'Test Log',
                ProFin__Potential_Policy__c = financeRecord.Id,
                RecordTypeId = signingDocRt.Id,
                ProFin__Power_Of_Attorney_Type__c = '3'
            );
            insert requestLog;

            Test.startTest();
            Map<String, Object> status = FinanceSummeryReportController.getStatus(
                financeRecord.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, status);
            System.assert(status.containsKey('Mislaka'));
        }
    }

    // --- Test #2: Empty related data ---
    @isTest
    static void testGetStatus_withEmptyData() {
        User user = setupTestUser();

        System.runAs(user) {
            RecordType generalRt = [
                SELECT Id
                FROM RecordType
                WHERE
                    DeveloperName = 'General'
                    AND sObjectType = 'ProFin__Finance_Consult__c'
                LIMIT 1
            ];

            ProFin__Finance_Consult__c financeRecord = new ProFin__Finance_Consult__c(
                Name = 'Test Finance Empty Data',
                RecordTypeId = generalRt.Id
            );
            insert financeRecord;

            // No related Load_Identifier__c or matching Request_Log__c

            Test.startTest();
            Map<String, Object> status = FinanceSummeryReportController.getStatus(
                financeRecord.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, status);
            System.assertEquals(
                '',
                String.valueOf(
                    ((Map<String, String>) status.get('Mislaka')).get('status')
                )
            );
            System.assertEquals(
                '',
                String.valueOf(
                    ((Map<String, String>) status.get('Mislaka')).get('pw')
                )
            );
            System.assertEquals(
                '',
                String.valueOf(
                    ((Map<String, String>) status.get('Har_Habituch'))
                        .get('status')
                )
            );
            System.assertEquals(
                '',
                String.valueOf(
                    ((Map<String, String>) status.get('Har_Habituch')).get('pw')
                )
            );
            System.assertEquals(
                '',
                String.valueOf(
                    ((Map<String, String>) status.get('Prat')).get('status')
                )
            );
        }
    }

    // --- Test #3: Simulate Exception (Trigger Catch Block) ---
    @isTest
    static void testGetStatus_forceException() {
        User user = setupTestUser();

        System.runAs(user) {
            RecordType generalRt = [
                SELECT Id
                FROM RecordType
                WHERE
                    DeveloperName = 'General'
                    AND sObjectType = 'ProFin__Finance_Consult__c'
                LIMIT 1
            ];

            ProFin__Finance_Consult__c financeRecord = new ProFin__Finance_Consult__c(
                Name = 'Test Finance Exception',
                RecordTypeId = generalRt.Id
            );
            insert financeRecord;

            // Delete the record to cause an exception during getStatus()
            delete financeRecord;

            Test.startTest();
            Map<String, Object> status = FinanceSummeryReportController.getStatus(
                financeRecord.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, status);
            System.assert(status.containsKey('Mislaka'));
            // Optional: check that maps are still returned even on error
        }
    }

    // --- Test #4: Test getFinanceRecordTypes() ---
    @isTest
    static void testGetFinanceRecordTypes() {
        User user = setupTestUser();

        System.runAs(user) {
            RecordType generalRt = [
                SELECT Id
                FROM RecordType
                WHERE
                    DeveloperName = 'General'
                    AND sObjectType = 'ProFin__Finance_Consult__c'
                LIMIT 1
            ];

            ProFin__Finance_Consult__c financeRecord = new ProFin__Finance_Consult__c(
                Name = 'Test Finance for Record Types',
                RecordTypeId = generalRt.Id
            );
            insert financeRecord;

            Test.startTest();
            List<Map<String, String>> recordTypes = FinanceSummeryReportController.getFinanceRecordTypes(
                financeRecord.Id
            );
            Test.stopTest();

            System.assertNotEquals(null, recordTypes);
            System.assert(recordTypes.size() > 0);
        }
    }
}