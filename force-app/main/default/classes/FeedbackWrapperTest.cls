@isTest
public class FeedbackWrapperTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    static void testGetLog() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create a record type for Load_Identifier__c with the developer name 'Mislaka'
                Id recordTypeId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                    .get('Mislaka')
                    .getRecordTypeId();

                // Insert a test Load_Identifier__c record
                Load_Identifier__c testLog = new Load_Identifier__c(
                    Name = 'Test Log',
                    File_Name__c = 'TestFile.csv',
                    Mislaka_Number__c = '12345',
                    RecordTypeId = recordTypeId
                );
                insert testLog;

                // Test case 1: Matching File_Name__c
                Load_Identifier__c result1 = FeedbackWrapper.getLog(
                    'TestFile.csv',
                    'Mislaka'
                );
                System.assertNotEquals(
                    null,
                    result1,
                    'Expected to find a log for the given File_Name__c'
                );
                System.assertEquals(
                    'TestFile.csv',
                    result1.File_Name__c,
                    'File_Name__c should match'
                );

                // Test case 2: Matching Mislaka_Number__c
                Load_Identifier__c result2 = FeedbackWrapper.getLog(
                    '12345',
                    'Mislaka'
                );
                System.assertNotEquals(
                    null,
                    result2,
                    'Expected to find a log for the given Mislaka_Number__c'
                );
                System.assertEquals(
                    '12345',
                    result2.Mislaka_Number__c,
                    'Mislaka_Number__c should match'
                );

                // Test case 3: No match found
                Load_Identifier__c result3 = FeedbackWrapper.getLog(
                    'NonExistentValue',
                    'Mislaka'
                );
                System.assertEquals(
                    null,
                    result3,
                    'Expected no log to be found for a non-existent value'
                );

                // Test case 4: Null input
                Load_Identifier__c result4 = FeedbackWrapper.getLog(
                    null,
                    'Mislaka'
                );
                System.assertEquals(
                    null,
                    result4,
                    'Expected no log to be found for null input'
                );
            }
        }
    }

    @isTest
    static void testNestedClasses() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Create an instance of MislakaFeedbackPayload
                FeedbackWrapper.MislakaFeedbackPayload payload = new FeedbackWrapper.MislakaFeedbackPayload();
                payload.loadKey = 'TestKey';
                payload.feedbackData = new FeedbackWrapper.MislakaFeedback();
                payload.feedbackData.SUG_MIMSHAK_LEGABAV_MUAVAR_HIZUN_CHOZER = 'TestValue1';
                payload.feedbackData.SHEM_HAKOVETZ = 'TestValue2';
                payload.feedbackData.MISPAR_HAKOVETZ = 'TestValue3';
                payload.feedbackData.RAMAT_MASHOV = 'TestValue4';
                payload.feedbackData.SUG_MASHOV = 'TestValue5';
                payload.feedbackData.SUG_DIVUACH = 'TestValue6';
                payload.feedbackData.KAMUT_RESHUMOT_TKINOT = '10';
                payload.feedbackData.KAMUT_RESHUMOT_KOLEL = '20';

                // Create and populate MashovBeramatReshuma
                List<FeedbackWrapper.MashovBeramatReshuma> mashovList = new List<FeedbackWrapper.MashovBeramatReshuma>();
                FeedbackWrapper.MashovBeramatReshuma mashov = new FeedbackWrapper.MashovBeramatReshuma();
                mashov.MISPAR_MISLAKA = '100';
                mashov.MISPAR_MEZAHE_RESHUMA = '200';
                mashov.STATUS_RESHUMA = 'Active';
                mashov.KOD_SHGIHA_BERAMAT_RESHUMA = 'Error123';
                mashov.MaaneMiYazran = new FeedbackWrapper.MaaneMiYazran();
                mashov.MaaneMiYazran.MAANE_BERAMAT_RESHUMA = 'Response123';
                mashov.PerutShgihaBeramatReshuma = new FeedbackWrapper.PerutShgihaBeramatReshuma();
                mashov.PerutShgihaBeramatReshuma.PERUT_SHGIHA_BERAMAT_RESHUMA = 'Details123';

                mashovList.add(mashov);
                // Assign mashov to feedbackData
                payload.feedbackData.MashovBeramatReshuma = mashovList;

                // Assertions to validate the nested structure
                System.assertEquals(
                    'TestKey',
                    payload.loadKey,
                    'Expected load_key to match'
                );
                System.assertEquals(
                    'TestValue1',
                    payload.feedbackData.SUG_MIMSHAK_LEGABAV_MUAVAR_HIZUN_CHOZER,
                    'Expected SUG_MIMSHAK_LEGABAV_MUAVAR_HIZUN_CHOZER to match'
                );
                System.assertEquals(
                    '100',
                    payload.feedbackData.MashovBeramatReshuma[0].MISPAR_MISLAKA,
                    'Expected MISPAR_MISLAKA to match'
                );
                System.assertEquals(
                    'Response123',
                    payload.feedbackData.MashovBeramatReshuma[0]
                        .MaaneMiYazran.MAANE_BERAMAT_RESHUMA,
                    'Expected MAANE_BERAMAT_RESHUMA to match'
                );
                System.assertEquals(
                    'Details123',
                    payload.feedbackData.MashovBeramatReshuma[0]
                        .PerutShgihaBeramatReshuma.PERUT_SHGIHA_BERAMAT_RESHUMA,
                    'Expected PERUT_SHGIHA_BERAMAT_RESHUMA to match'
                );
            }
        }
    }
}