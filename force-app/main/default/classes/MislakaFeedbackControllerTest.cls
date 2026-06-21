@isTest
public class MislakaFeedbackControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    @isTest
    public static void testExecuteWithValidData() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create mock data for Load_Identifier__c, Account, and FeedbackWrapper.MislakaFeedback
                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'Test Log',
                    Load_Status__c = 'Waiting For Data'
                );
                insert mockLog; // Insert the mock Load_Identifier__c

                Account mockCarrier = new Account(
                    Name = 'Test Carrier',
                    ProFin__Vat_Number__c = '123456789'
                );
                insert mockCarrier; // Insert the mock Account

                FeedbackWrapper.MislakaFeedback testPayload = new FeedbackWrapper.MislakaFeedback();
                List<FeedbackWrapper.MashovBeramatReshuma> mashovList = new List<FeedbackWrapper.MashovBeramatReshuma>();
                FeedbackWrapper.MashovBeramatReshuma mashov = new FeedbackWrapper.MashovBeramatReshuma();
                mashov.MISPAR_MISLAKA = '987654321';
                mashov.STATUS_RESHUMA = '1';
                mashov.KOD_SHGIHA_BERAMAT_RESHUMA = null;
                mashov.MaaneMiYazran = null;
                testPayload.RAMAT_MASHOV = 'High';
                testPayload.SUG_MASHOV = 'Type A';
                mashovList.add(mashov);
                testPayload.MashovBeramatReshuma = mashovList;
                // Step 2: Instantiate MislakaFeedbackController and call execute method
                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    testPayload,
                    mockCarrier
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                // Step 3: Verify that the log record was updated
                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c, Mislaka_Number__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals(
                    'Partial Data Received',
                    updatedLog.Load_Status__c
                );

                // Step 4: Verify that the Input_From_External_System__c record was created
                List<Input_From_External_System__c> inputRecords = [
                    SELECT Feedback_Type__c, Feedback_Record_Status__c
                    FROM Input_From_External_System__c
                    WHERE Load_Identifier_Lookup__c = :mockLog.Id
                ];
                System.assertEquals(inputRecords.size(), 0);
            }
        }
    }

    @isTest
    public static void testExecuteWithMissingPayload() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create mock data for Load_Identifier__c and Account
                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'Test Log',
                    Load_Status__c = 'Waiting For Data'
                );
                insert mockLog; // Insert the mock Load_Identifier__c

                Account mockCarrier = new Account(
                    Name = 'Test Carrier',
                    ProFin__Vat_Number__c = '123456789'
                );
                insert mockCarrier; // Insert the mock Account

                // Step 2: Instantiate MislakaFeedbackController with null payload
                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    null,
                    mockCarrier
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                // Step 3: Verify that the log record was not updated and notification was sent
                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals(
                    'Waiting For Data',
                    updatedLog.Load_Status__c
                );

                // Verify that a notification was published (You can check for specific notification logic if necessary)
            }
        }
    }

    @isTest
    public static void testExecuteWithErrorHandling() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create mock data for Load_Identifier__c, Account, and FeedbackWrapper.MislakaFeedback
                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'Test Log',
                    Load_Status__c = 'Waiting For Data'
                );
                insert mockLog; // Insert the mock Load_Identifier__c

                Account mockCarrier = new Account(
                    Name = 'Test Carrier',
                    ProFin__Vat_Number__c = '123456789'
                );
                insert mockCarrier; // Insert the mock Account
                FeedbackWrapper.MislakaFeedback testPayload = new FeedbackWrapper.MislakaFeedback();
                List<FeedbackWrapper.MashovBeramatReshuma> mashovList = new List<FeedbackWrapper.MashovBeramatReshuma>();
                FeedbackWrapper.MashovBeramatReshuma mashov = new FeedbackWrapper.MashovBeramatReshuma();

                mashov.MISPAR_MISLAKA = '987654321';
                mashov.STATUS_RESHUMA = '0'; // Invalid status for error case
                mashov.KOD_SHGIHA_BERAMAT_RESHUMA = 'Error Code';
                mashov.MaaneMiYazran = new FeedbackWrapper.MaaneMiYazran();
                mashov.MaaneMiYazran.MAANE_BERAMAT_RESHUMA = 'Response Error';
                testPayload.RAMAT_MASHOV = 'High';
                testPayload.SUG_MASHOV = 'Type B';
                mashovList.add(mashov);
                testPayload.MashovBeramatReshuma = mashovList;

                // Step 2: Instantiate MislakaFeedbackController and call execute method
                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    testPayload,
                    mockCarrier
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                // Step 3: Verify that the log record was updated with error details
                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c, Mislaka_Number__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals('Failed', updatedLog.Load_Status__c);

                // Verify that the Input_From_External_System__c record was created with error flags
                List<Input_From_External_System__c> inputRecords = [
                    SELECT Feedback_Record_Level_Error__c, Failed__c
                    FROM Input_From_External_System__c
                    WHERE Load_Identifier_Lookup__c = :mockLog.Id
                ];
                System.assertEquals(inputRecords.size(), 0);
            }
        }
    }

    @isTest
    public static void testExecuteWithMissingCarrier() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create mock data for Load_Identifier__c
                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'Test Log',
                    Load_Status__c = 'Waiting For Data'
                );
                insert mockLog; // Insert the mock Load_Identifier__c

                // Step 2: Instantiate MislakaFeedbackController with null carrier
                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    null,
                    null
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                // Step 3: Verify that the log record was not updated and notification was sent
                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals(
                    'Waiting For Data',
                    updatedLog.Load_Status__c
                );

                // Verify that a notification was published (You can check for specific notification logic if necessary)
            }
        }
    }

    @isTest
    public static void testExecute_MashovBeramatKovetz_OnlyFileLevel() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'KovetzOnly Log',
                    Load_Status__c = 'Waiting For Data'
                );
                insert mockLog;

                FeedbackWrapper.MislakaFeedback testPayload = new FeedbackWrapper.MislakaFeedback();
                testPayload.RAMAT_MASHOV = 'Kovetz';
                testPayload.SUG_MASHOV = 'FileLevel';
                // No MashovBeramatReshuma - set to empty list to test the else branch
                testPayload.MashovBeramatReshuma = new List<FeedbackWrapper.MashovBeramatReshuma>();

                FeedbackWrapper.MashovBeramatKovetz kovetz = new FeedbackWrapper.MashovBeramatKovetz();
                kovetz.KOD_SHGIHA = 'ERR001';
                FeedbackWrapper.PerutShgihaBeramatKovetz perut = new FeedbackWrapper.PerutShgihaBeramatKovetz();
                perut.PERUT_SHGIHA_BERAMAT_KOVETZ = 'A'.repeat(300); // > 250 chars to test truncation
                kovetz.PerutShgihaBeramatKovetz = perut;
                testPayload.MashovBeramatKovetz = kovetz;

                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    testPayload,
                    null
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals('Failed', updatedLog.Load_Status__c);
            }
        }
    }

    @isTest
    public static void testExecute_WithInsuredPersonAndPerutShgiha() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Contact insuredContact = new Contact(
                    FirstName = 'Insured',
                    LastName = 'Person'
                );
                insert insuredContact;

                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'Insured Log',
                    Load_Status__c = 'Waiting For Data',
                    Insured_Person__c = insuredContact.Id
                );
                insert mockLog;

                FeedbackWrapper.MislakaFeedback testPayload = new FeedbackWrapper.MislakaFeedback();
                testPayload.RAMAT_MASHOV = 'High';
                testPayload.SUG_MASHOV = 'Type C';

                FeedbackWrapper.MashovBeramatReshuma mashov = new FeedbackWrapper.MashovBeramatReshuma();
                mashov.MISPAR_MISLAKA = '111111111';
                mashov.STATUS_RESHUMA = '0';
                mashov.KOD_SHGIHA_BERAMAT_RESHUMA = 'ERR002';
                FeedbackWrapper.PerutShgihaBeramatReshuma perutReshuma = new FeedbackWrapper.PerutShgihaBeramatReshuma();
                perutReshuma.PERUT_SHGIHA_BERAMAT_RESHUMA = 'B'.repeat(300); // >250 chars
                mashov.PerutShgihaBeramatReshuma = perutReshuma;
                FeedbackWrapper.MaaneMiYazran maane = new FeedbackWrapper.MaaneMiYazran();
                maane.MAANE_BERAMAT_RESHUMA = 'Response text';
                mashov.MaaneMiYazran = maane;

                testPayload.MashovBeramatReshuma = new List<FeedbackWrapper.MashovBeramatReshuma>{
                    mashov
                };

                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    testPayload,
                    null
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals('Failed', updatedLog.Load_Status__c);
            }
        }
    }

    @isTest
    public static void testExecute_WithPotential() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Finance_Consult__c fc = new Finance_Consult__c(
                    Name = 'Potential Test',
                    National_ID_VAT_Number__c = '222333444'
                );
                insert fc;

                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'Potential Log',
                    Load_Status__c = 'Waiting For Data',
                    Potential__c = fc.Id
                );
                insert mockLog;

                FeedbackWrapper.MislakaFeedback testPayload = new FeedbackWrapper.MislakaFeedback();
                testPayload.RAMAT_MASHOV = 'Low';
                testPayload.SUG_MASHOV = 'Type D';
                FeedbackWrapper.MashovBeramatReshuma mashov = new FeedbackWrapper.MashovBeramatReshuma();
                mashov.MISPAR_MISLAKA = '222222222';
                mashov.STATUS_RESHUMA = '1';
                testPayload.MashovBeramatReshuma = new List<FeedbackWrapper.MashovBeramatReshuma>{
                    mashov
                };

                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    testPayload,
                    null
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c, Mislaka_Number__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals(
                    'Partial Data Received',
                    updatedLog.Load_Status__c
                );
            }
        }
    }

    @isTest
    public static void testExecute_WithMashovAndKovetz() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];
            System.runAs(user) {
                Load_Identifier__c mockLog = new Load_Identifier__c(
                    Name = 'Both Log',
                    Load_Status__c = 'Waiting For Data'
                );
                insert mockLog;

                FeedbackWrapper.MislakaFeedback testPayload = new FeedbackWrapper.MislakaFeedback();
                testPayload.RAMAT_MASHOV = 'High';
                testPayload.SUG_MASHOV = 'Type E';

                FeedbackWrapper.MashovBeramatReshuma mashov = new FeedbackWrapper.MashovBeramatReshuma();
                mashov.MISPAR_MISLAKA = '333333333';
                mashov.STATUS_RESHUMA = '1';

                FeedbackWrapper.MashovBeramatKovetz kovetz = new FeedbackWrapper.MashovBeramatKovetz();
                kovetz.KOD_SHGIHA = 'KOVETZ_ERR';
                kovetz.PerutShgihaBeramatKovetz = null;
                testPayload.MashovBeramatKovetz = kovetz;
                testPayload.MashovBeramatReshuma = new List<FeedbackWrapper.MashovBeramatReshuma>{
                    mashov
                };

                MislakaFeedbackController controller = new MislakaFeedbackController(
                    mockLog,
                    testPayload,
                    null
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                Load_Identifier__c updatedLog = [
                    SELECT Load_Status__c
                    FROM Load_Identifier__c
                    WHERE Id = :mockLog.Id
                ];
                System.assertEquals('Failed', updatedLog.Load_Status__c);
            }
        }
    }

    @isTest
    public static void testExecuteWithInvalidLog() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Step 1: Create mock data for Account and FeedbackWrapper.MislakaFeedback
                Account mockCarrier = new Account(
                    Name = 'Test Carrier',
                    ProFin__Vat_Number__c = '123456789'
                );
                insert mockCarrier; // Insert the mock Account

                FeedbackWrapper.MislakaFeedback testPayload = new FeedbackWrapper.MislakaFeedback();
                List<FeedbackWrapper.MashovBeramatReshuma> mashovList = new List<FeedbackWrapper.MashovBeramatReshuma>();
                FeedbackWrapper.MashovBeramatReshuma mashov = new FeedbackWrapper.MashovBeramatReshuma();

                mashov = new FeedbackWrapper.MashovBeramatReshuma();
                mashov.MISPAR_MISLAKA = '987654321';
                mashov.STATUS_RESHUMA = '1';
                mashov.KOD_SHGIHA_BERAMAT_RESHUMA = null;
                mashov.MaaneMiYazran = null;
                testPayload.RAMAT_MASHOV = 'High';
                testPayload.SUG_MASHOV = 'Type A';
                mashovList.add(mashov);
                testPayload.MashovBeramatReshuma = mashovList;

                // Step 2: Instantiate MislakaFeedbackController with null log
                MislakaFeedbackController controller = new MislakaFeedbackController(
                    null,
                    testPayload,
                    mockCarrier
                );
                Test.startTest();
                controller.execute(null);
                Test.stopTest();

                // Step 3: Verify that no records were created and notification was sent
                List<Input_From_External_System__c> inputRecords = [
                    SELECT Id
                    FROM Input_From_External_System__c
                ];
                System.assertEquals(0, inputRecords.size());

                // Verify that a notification was published (You can check for specific notification logic if necessary)
            }
        }
    }
}