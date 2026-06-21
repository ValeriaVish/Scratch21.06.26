@isTest
public class MislakaBuilderTest {
    @testSetup
    static void setupTestData() {
        UserWithPermissionSet.createSystemAdministartorWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a test Account (Carrier)
                Account carrier = new Account(Name = 'Test Carrier');
                insert carrier;

                Account household = new Account(Name = 'Test Household');
                insert household;

                Contact contact = new Contact(
                    FirstName = 'test',
                    LastName = 'contact'
                );
                insert contact;

                Finance_Consult__c lead = new Finance_Consult__c(
                    First_Name__c = 'test',
                    Last_Name__c = 'lead'
                );
                insert lead;

                // Create a test Load Identifier
                Load_Identifier__c loadId = new Load_Identifier__c(
                    Name = 'TestLoad',
                    File_Name__c = 'TestFile.csv'
                );
                insert loadId;

                // Create a test Load Identifier
                Load_Identifier__c loadIdFinance = new Load_Identifier__c(
                    Name = 'loadIdFinance',
                    File_Name__c = 'TestFile.csv',
                    Potential__c = lead.Id,
                    Event_Type__c = '9100'
                );

                insert loadIdFinance;

                Life_Policy__c life = new Life_Policy__c(
                    Name = 'test p',
                    Policy_Number__c = '321315'
                );
                insert life;
            }
        }
    }

    @isTest
    static void testUpdateRelated() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Arrange (create context and dependent data)
                Finance_Consult__c lead = [
                    SELECT Id
                    FROM Finance_Consult__c
                    WHERE First_Name__c = 'test'
                    LIMIT 1
                ];

                Contact contact = new Contact(LastName = 'updateRelated');
                insert contact;

                Account hh = new Account(Name = 'Household For Update');
                insert hh;

                // Insert a child record with null Insured_Person__c and link to Finance_Consult__c
                Other_Balances__c other = new Other_Balances__c(
                    Finance_Consult__c = lead.Id,
                    Insured_Person__c = null
                );
                insert other;

                // Construct the InputWrapper as required by your method
                MislakaBuilder.InputWrapper input = new MislakaBuilder.InputWrapper();
                input.recordId = lead.Id;
                input.contactId = contact.Id;
                input.housholdId = hh.Id;

                List<MislakaBuilder.InputWrapper> inputs = new List<MislakaBuilder.InputWrapper>{
                    input
                };

                // Act
                Test.startTest();
                MislakaBuilder.updateRelated(inputs);
                Test.stopTest();

                // Assert: reload and check
                Other_Balances__c updated = [
                    SELECT Id, Insured_Person__c, Household__c
                    FROM Other_Balances__c
                    WHERE Id = :other.Id
                ];
                System.assertEquals(
                    contact.Id,
                    updated.Insured_Person__c,
                    'Insured_Person__c should be updated'
                );
                System.assertEquals(
                    hh.Id,
                    updated.Household__c,
                    'Household__c should be updated'
                );
            }
        }
    }

    @isTest
    static void testCreateAccount() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Arrange: construct a dummy wrapper
                MislakaWrapper.YeshutLakoach lakoach = new MislakaWrapper.YeshutLakoach();
                lakoach.SHEM_PRATI = 'TestFirst';
                lakoach.SHEM_MISHPACHA = 'TestLast';
                lakoach.MISPAR_ZIHUY_LAKOACH = '123456789';

                // Act
                MislakaBuilder builder = new MislakaBuilder();
                Account acc = builder.createAccount(lakoach);

                // Assert
                System.assertEquals('TestLast', acc.Name, 'Account Name');
                System.assertEquals(
                    '123456789',
                    acc.National_ID__c,
                    'National_ID__c'
                );
                System.assert(
                    acc.RecordTypeId != null,
                    'Should have a record type'
                );
            }
        }
    }

    @isTest
    static void testCreateContact() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.YeshutLakoach lakoach = new MislakaWrapper.YeshutLakoach();
                lakoach.SHEM_PRATI = 'Firsty';
                lakoach.SHEM_MISHPACHA = 'Lasty';
                lakoach.MISPAR_ZIHUY_LAKOACH = '642135798';
                lakoach.MIN = 'Male';
                lakoach.MISPAR_TELEPHONE_KAVI = '0501111111';
                lakoach.MATZAV_MISHPACHTI = '2';

                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Contact c = builder.createContact(lakoach, acc);

                System.assertEquals('Firsty', c.FirstName);
                System.assertEquals('Lasty', c.LastName);
                System.assertEquals('642135798', c.National_ID__c);
                System.assertEquals('2', c.Marital_Status__c);
            }
        }
    }

    @isTest
    static void testHandleEmployerWithExistEmployer() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Setup
                MislakaWrapper.YeshutMaasik maasik = new MislakaWrapper.YeshutMaasik();
                maasik.SHEM_MAASIK = 'Employer Ltd';
                maasik.MISPAR_MEZAHE_MAASIK = '5555';
                maasik.SUG_MEZAHE_MAASIK = '01';
                maasik.MISPAR_TIK_NIKUIIM = '66';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                List<SObject> results = builder.handleEmployer(
                    maasik,
                    insured,
                    policy,
                    log,
                    acc
                );

                System.assertEquals(
                    1,
                    results.size(),
                    'With existEmployer only returns Employer_to_Life_Policy__c'
                );
                Employer_to_Life_Policy__c employerLink = (Employer_to_Life_Policy__c) results[0];
                System.assertEquals(
                    '5555',
                    employerLink.Employer_Identifier_Number__c
                );
                System.assertEquals(
                    '01',
                    employerLink.Employer_Identifier_Type__c
                );
            }
        }
    }

    @isTest
    static void testHandleEmployerWithoutExistEmployer() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.YeshutMaasik maasik = new MislakaWrapper.YeshutMaasik();
                maasik.SHEM_MAASIK = 'Employer Ltd';
                maasik.MISPAR_MEZAHE_MAASIK = '5555';
                maasik.SUG_MEZAHE_MAASIK = '01';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                MislakaBuilder builder = new MislakaBuilder();
                List<SObject> results = builder.handleEmployer(
                    maasik,
                    insured,
                    policy,
                    log,
                    null
                );

                System.assertEquals(
                    2,
                    results.size(),
                    'Should return Account, Employer_to_Lead__c, and Employer_to_Life_Policy__c'
                );
                for (SObject insuredObject : results) {
                    if (insuredObject instanceof Account) {
                        Account employer = (Account) insuredObject;
                        System.assertEquals('Employer Ltd', employer.Name);
                        System.assertEquals('5555', employer.National_ID__c);
                    } else if (insuredObject instanceof Employer_to_Lead__c) {
                        Employer_to_Lead__c employerToLead = (Employer_to_Lead__c) insuredObject;
                    } else if (insuredObject instanceof Employer_to_Lead__c) {
                        Employer_to_Life_Policy__c employerToPolicy = (Employer_to_Life_Policy__c) insuredObject;
                    }
                }
            }
        }
    }

    @isTest
    static void testCreateInsuredPersonOnPolicy() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.Mutav mutav = new MislakaWrapper.Mutav();
                mutav.SHEM_PRATI_MUTAV = 'Insured';
                mutav.MISPAR_ZIHUY_MUTAV = '1';
                Contact contact = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                List<SObject> insured = builder.handleInsuredPersonOnPolicy(
                    mutav,
                    policy,
                    acc,
                    contact,
                    log
                );
            }
        }
    }

    @isTest
    static void testCreatePolicy() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Prepare wrapper
                MislakaWrapper.Policy payload = new MislakaWrapper.Policy();
                payload.MISPAR_POLISA_O_HESHBON = 'PNUM001';
                payload.SHEM_TOCHNIT = 'PremiumPlan';
                payload.MPR_MEFITZ_BE_YATZRAN = '100';
                // ...add more fields to cover mapping if needed...

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Id policyRecordTypeId = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                    .get('Pension_Fund')
                    .getRecordTypeId();
                Map<String, Agent_Number__c> agentsByAgentNumber = new Map<String, Agent_Number__c>();
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                MislakaBuilder builder = new MislakaBuilder();
                Life_Policy__c policy = builder.createPolicy(
                    payload,
                    acc,
                    insured,
                    null,
                    carrier,
                    policyRecordTypeId,
                    agentsByAgentNumber,
                    log,
                    'Mislaka'
                );

                System.assertNotEquals(null, policy);
                System.assertEquals(
                    'Mislaka',
                    policy.Source__c,
                    'Source should be set to Mislaka'
                );

                // Test with Mislaka_2100 source
                Life_Policy__c policy2100 = builder.createPolicy(
                    payload,
                    acc,
                    insured,
                    null,
                    carrier,
                    policyRecordTypeId,
                    agentsByAgentNumber,
                    log,
                    'Mislaka_2100'
                );
                System.assertEquals(
                    'Mislaka_2100',
                    policy2100.Source__c,
                    'Source should be set to Mislaka_2100'
                );

                // Test with Insurance Company source
                Life_Policy__c policyIns = builder.createPolicy(
                    payload,
                    acc,
                    insured,
                    null,
                    carrier,
                    policyRecordTypeId,
                    agentsByAgentNumber,
                    log,
                    'Insurance Company'
                );
                System.assertEquals(
                    'Insurance Company',
                    policyIns.Source__c,
                    'Source should be set to Insurance Company'
                );
            }
        }
    }

    @isTest
    static void testCreateCover() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.Kisui kisui = new MislakaWrapper.Kisui();
                kisui.MISPAR_KISUI_BE_YATZRAN = 'COV-1';
                kisui.SHEM_KISUI_YATZRAN = 'Main Cover';
                kisui.SUG_KISUI_ETZEL_YATZRAN = 'Basic';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Policy_Coverage__c cover = builder.createCover(
                    kisui,
                    policy,
                    acc,
                    insured,
                    null,
                    log,
                    'Mislaka'
                );
                System.assertEquals('COV-1', cover.Code_Coverage_Appendix__c);
                System.assertEquals('Main Cover', cover.Name);
                System.assertEquals('Basic', cover.Coverage_Type_At_Carrier__c);
                System.assertEquals(
                    'Mislaka',
                    cover.Source__c,
                    'Source should be set to Mislaka'
                );

                // Test with Mislaka_2100 source
                Policy_Coverage__c cover2100 = builder.createCover(
                    kisui,
                    policy,
                    acc,
                    insured,
                    null,
                    log,
                    'Mislaka_2100'
                );
                System.assertEquals(
                    'Mislaka_2100',
                    cover2100.Source__c,
                    'Source should be set to Mislaka_2100'
                );

                // Test with Insurance Company source
                Policy_Coverage__c coverIns = builder.createCover(
                    kisui,
                    policy,
                    acc,
                    insured,
                    null,
                    log,
                    'Insurance Company'
                );
                System.assertEquals(
                    'Insurance Company',
                    coverIns.Source__c,
                    'Source should be set to Insurance Company'
                );
            }
        }
    }

    @isTest
    static void testCreatePowerOfAttorneyDetails() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PerutMeyupeKoach pow = new MislakaWrapper.PerutMeyupeKoach();
                pow.KAYAM_MEYUPE_KOACH = '1';
                pow.SUG_ZIHUY = 'TypeX';
                pow.MEYOPE_ZIHUY = '987';
                pow.SHEM_MEYUPE_KOACH = 'AgentName';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                MislakaBuilder builder = new MislakaBuilder();
                ProFin__Power_of_Attorney_Details__c powRes = builder.createPowerOfAttorneyDetails(
                    pow,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals(
                    '987',
                    powRes.Attorney_in_Fact_Identification__c
                );
                System.assertEquals(
                    'AgentName',
                    powRes.Attorney_in_Fact_Name__c
                );
            }
        }
    }

    @isTest
    static void testCreateOtherBalance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Prepare context and mock data
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Finance_Consult__c testLead = [
                    SELECT Id
                    FROM Finance_Consult__c
                    WHERE First_Name__c = 'test'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c, Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];

                Contact contact = new Contact(LastName = 'Test');
                insert contact;

                // Mock payload (adjust field names as your project)
                MislakaWrapper.YitrotShonot otherBalancePayload = new MislakaWrapper.YitrotShonot();
                // Populate some fields expected by decimalFields/stringFields mapping
                otherBalancePayload.TZVIRAT_PITZUIM_PTURIM_MAAVIDIM_KODMIM = '10.5';
                otherBalancePayload.KAYAM_RETZEF_PITZUIM_KITZBA = 'Yes';

                // Call method
                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Other_Balances__c result = builder.createOtherBalance(
                    otherBalancePayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                // Asserts
                System.assertEquals(
                    log.Potential__c,
                    result.Finance_Consult__c,
                    'Finance Consult should be mapped'
                );
                System.assertEquals(
                    policy.Id,
                    result.Life_Policy__c,
                    'Policy should be mapped'
                );
                System.assertEquals(
                    testAccount.Id,
                    result.Household__c,
                    'Account should be mapped'
                );
                System.assertEquals('Yes', result.Pension_Continuity_Exists__c);
                System.assertEquals(
                    10.5,
                    result.Accumulated_Severance_Previous_Employers__c
                );
            }
        }
    }

    @isTest
    static void testCreateliquidityBenfit() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c, Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'Test');
                insert contact;

                MislakaWrapper.NesilutTag liquiWrapper = new MislakaWrapper.NesilutTag();
                liquiWrapper.YITRAT_KASPEY_TAGMULIM = '1000.45';
                liquiWrapper.MOED_NEZILUT_TAGMULIM = '';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Liquidity_and_Benefit__c record = builder.createliquidityBenfit(
                    liquiWrapper,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals(
                    log.Potential__c,
                    record.Finance_Consult__c
                );
                System.assertEquals(testAccount.Id, record.Household__c);
                System.assertEquals(
                    1000.45,
                    record.Available_Benefit_Funds_Balance__c
                );
                System.assertEquals(policy.Id, record.Life_Policy__c);
                System.assertEquals(contact.Id, record.Insured_Person__c);
            }
        }
    }

    @isTest
    static void testCreatePeriodBalance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c, Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'Test');
                insert contact;

                MislakaWrapper.PerutYitraLeTkufa wrapper = new MislakaWrapper.PerutYitraLeTkufa();
                wrapper.KOD_TECHULAT_SHICHVA = 'A';
                wrapper.TIKRAT_HAFKADA_MUTEVET = 'B';
                wrapper.REKIV_ITRA_LETKUFA = 'C';
                wrapper.SUG_ITRA_LETKUFA = 'D';
                wrapper.SACH_ITRA_LESHICHVA_BESHACH = '400';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Period_Balance_Details__c record = builder.createPeriodBalance(
                    wrapper,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals('A', record.Layer_Start_Code__c);
                System.assertEquals('B', record.Adjusted_Deposit_Ceiling__c);
                System.assertEquals(
                    'C',
                    record.Balance_Component_for_Period__c
                );
                System.assertEquals('D', record.Balance_Type_for_Period__c);
                System.assertEquals(400, record.Total_Layer_Balance_NIS__c);
            }
        }
    }

    @isTest
    static void testCreatePerutLesofShana() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c, Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestSofShana');
                insert contact;

                MislakaWrapper.PerutYitrotLesofShanaKodemet shanaPayload = new MislakaWrapper.PerutYitrotLesofShanaKodemet();
                shanaPayload.YITRAT_SOF_SHANA = '50.50';
                shanaPayload.ERECH_PIDYON_SOF_SHANA = '22.22';
                shanaPayload.ERECH_MESOLAK_SOF_SHANA = '30.30';
                shanaPayload.YISKON_YITRAT_KESAFIM = '9.99';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Balance_Details_for_End_of_Previous_Year__c result = builder.createPerutLesofShana(
                    shanaPayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals(
                    log.Potential__c,
                    result.Finance_Consult__c
                );
                System.assertEquals(50.50, result.End_of_Year_Balance__c);
                System.assertEquals(22.22, result.End_of_Year_Paid_Up_Value__c);
                System.assertEquals(
                    30.30,
                    result.End_of_Year_Redemption_Value__c
                );
                System.assertEquals(
                    9.99,
                    result.Financial_Risk_of_Fund_Balance__c
                );
            }
        }
    }

    @isTest
    static void testCreateReportActualExpense() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c, Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestExpense');
                insert contact;

                MislakaWrapper.HotzaotBafoalLehodeshDivoach expensePayload = new MislakaWrapper.HotzaotBafoalLehodeshDivoach();
                expensePayload.OFEN_GEVIAT_DMEI_BITUACH = '1';
                expensePayload.SHEUR_DMEI_NIHUL_HAFKADA = '1.7';
                expensePayload.TOTAL_DMEI_NIHUL_HAFKADA = '18.00';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Reported_Month_Actual_Expenses__c result = builder.createReportActualExpense(
                    expensePayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals(
                    '1',
                    result.Insurance_Fee_Collection_Method__c
                );
                System.assertEquals(testAccount.Id, result.Household__c);
            }
        }
    }

    @isTest
    static void testCreateArrears() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT
                        Id,
                        Potential__c,
                        Event_Type__c,
                        ProFin__Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestArrears');
                insert contact;

                MislakaWrapper.ChovPigur arrearsPayload = new MislakaWrapper.ChovPigur();
                arrearsPayload.KAYAM_CHOV_O_PIGUR = '1';
                arrearsPayload.MISPAR_CHODSHEI_PIGUR = '3';
                arrearsPayload.SUG_HOV = '2';
                arrearsPayload.TOTAL_CHOVOT_O_PIGURIM = '78.5';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Arrears__c result = builder.createArrears(
                    arrearsPayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals('1', result.Debt_or_Arrears_Exists__c);
                System.assertEquals('3', result.Number_of_Arrears_Months__c);
                System.assertEquals('2', result.Debt_Type__c);
                System.assertEquals(78.5, result.Total_Debts_or_Arrears__c);
            }
        }
    }

    @isTest
    static void testCreateWithdrawlTransfer() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT
                        Id,
                        Potential__c,
                        Event_Type__c,
                        ProFin__Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestWithdraw');
                insert contact;

                MislakaWrapper.MeshichaNiud withdrawPayload = new MislakaWrapper.MeshichaNiud();
                withdrawPayload.KOD_SUG_PEULA = '1';
                withdrawPayload.RACHIV_NIMSHACH_NUYAD = '2';
                withdrawPayload.SCHOOM_MESHICHA_NIUD = '700';
                withdrawPayload.KNAS_MESHICHA_NIUD = '77.2';
                withdrawPayload.TAARICH_BIZOA = '';
                withdrawPayload.TAARICH_ERECH = '';
                withdrawPayload.MOED_KOVEA = '';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Withdrawal_Transfer__c result = builder.createWithdrawlTransfer(
                    withdrawPayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals('1', result.Action_Type_Code__c);
                System.assertEquals('2', result.Ported_Component__c);
                System.assertEquals(
                    700,
                    result.Portability_Withdrawal_Amount__c
                );
                System.assertEquals(
                    77.2,
                    result.Portability_Withdrawal_Penalty__c
                );
            }
        }
    }

    @isTest
    static void testCreateStartYearDeposite() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT
                        Id,
                        Potential__c,
                        Event_Type__c,
                        ProFin__Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestStartYear');
                insert contact;

                MislakaWrapper.PerutHafkadotMetchilatShana startYearDepositPayload = new MislakaWrapper.PerutHafkadotMetchilatShana();
                startYearDepositPayload.KOD_SUG_HAFKADA = '1';
                startYearDepositPayload.SUG_HAFRASHA = '1';
                startYearDepositPayload.SUG_MAFKID = '1';
                startYearDepositPayload.KOD_MEZAHE_KOPA_MAAVIRA = 'OID001';
                startYearDepositPayload.SHEM_KOPA_MAAVIRA = 'Fund A';
                startYearDepositPayload.SCHUM_HAFKADA_SHESHULAM = '1200.0';
                startYearDepositPayload.SACHAR_BERAMAT_HAFKADA = '8000.0';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Deposit_Details_from_Start_of_Year__c result = builder.createStartYearDeposite(
                    startYearDepositPayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals('1', result.Deposit_Type_Code__c);
                System.assertEquals('1', result.Contribution_Type__c);
                System.assertEquals('1', result.Contributor_Type__c);
                System.assertEquals(
                    'OID001',
                    result.Transferring_Fund_Identifier_Code__c
                );
                System.assertEquals('Fund A', result.Transferring_Fund_Name__c);
                System.assertEquals(1200.0, result.Paid_Deposit_Amount__c);
                System.assertEquals(8000.0, result.Salary_at_Deposit_Level__c);
            }
        }
    }

    @isTest
    static void testCreateDetailsLastDeposit() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT
                        Id,
                        Potential__c,
                        Event_Type__c,
                        ProFin__Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestLastDeposit');
                insert contact;

                MislakaWrapper.PerutHafkadaAchrona lastDepositPayload = new MislakaWrapper.PerutHafkadaAchrona();
                lastDepositPayload.KOD_SUG_HAFKADA = '1';
                lastDepositPayload.SUG_HAFRASHA = '2';
                lastDepositPayload.SUG_MAFKID = '1';
                lastDepositPayload.SACHAR_BERAMAT_HAFKADA = '7800.0';
                lastDepositPayload.SCHUM_HAFKADA_SHESHULAM = '1400.0';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Details_of_Last_Deposit__c result = builder.createDetailsLastDeposit(
                    lastDepositPayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals('1', result.Deposit_Type_Code__c);
                System.assertEquals('2', result.Contribution_Type__c);
                System.assertEquals('1', result.Contributor_Type__c);
                System.assertEquals(7800.0, result.Salary_at_Deposit_Level__c);
                System.assertEquals(1400.0, result.Paid_Deposit_Amount__c);
            }
        }
    }

    @isTest
    static void testCreateLastDepositDetails() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c, Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestDepositDetails');
                insert contact;

                MislakaWrapper.PerutPirteiHafkadaAchrona depositDetailsPayload = new MislakaWrapper.PerutPirteiHafkadaAchrona();
                depositDetailsPayload.SUG_HAFKADA = '1';
                depositDetailsPayload.TOTAL_HAFKADA = '300.0';
                depositDetailsPayload.HAFKADA_LEHISCHON_A = '100.0';
                depositDetailsPayload.HAFKADA_LEHISCHON_B = '200.0';
                depositDetailsPayload.TOTAL_HAFKADA_ACHRONA = '350.0';
                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Last_Deposit_Details__c result = builder.createLastDepositDetails(
                    depositDetailsPayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals('1', result.Type_of_Deposit__c);
                System.assertEquals(300.0, result.Total_Deposits__c);
                System.assertEquals(100.0, result.Deposit_to_Savings_A__c);
                System.assertEquals(200.0, result.Deposit_to_Savings_B__c);
                System.assertEquals(350.0, result.Total_of_Last_Deposit__c);
            }
        }
    }

    @isTest
    static void testCreateBalanceDetails() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Account testAccount = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c, Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE Name = 'loadIdFinance'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Contact contact = new Contact(LastName = 'TestBalanceDetails');
                insert contact;

                MislakaWrapper.PerutMitryot balancePayload = new MislakaWrapper.PerutMitryot();
                balancePayload.KAYAM_KISUY_BITUCHI_COLECTIVI_LEAMITIM = '1';
                balancePayload.SHEM_MEVATACHAT = '1';
                balancePayload.KOD_SUG_MUTZAR_BITUACH = '1';
                balancePayload.MESHALEM_DMEI_HABITUAH = '1';
                balancePayload.HAIM_NECHTAM_TOFES_HITZTARFUT = '1';
                balancePayload.TADIRUT_HATSHLUM = '2';
                balancePayload.SCHUM_BITUACH = '150000.0';
                balancePayload.ALUT_KISUI = '500.0';

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Balance_Detail__c result = builder.createBalanceDetails(
                    balancePayload,
                    policy,
                    testAccount,
                    contact,
                    testAccount,
                    log
                );
                Test.stopTest();

                System.assertEquals(
                    '1',
                    result.Is_There_Collective_Insurance_Coverage__c
                );
                System.assertEquals('1', result.Name_of_Insurance_Company__c);
                System.assertEquals(
                    '1',
                    result.The_Insurance_Coverage_Provided__c
                );
                System.assertEquals('1', result.Payer_of_Insurance_Premiums__c);
                System.assertEquals(
                    '1',
                    result.Has_a_Membership_Form_Been_Signed__c
                );
                System.assertEquals('2', result.Payment_Frequency__c);
                System.assertEquals(150000.0, result.Insurance_Amount__c);
                System.assertEquals(500.0, result.Cost_of_Coverage__c);
            }
        }
    }

    @isTest
    static void testHandleDelete_MultipleTypes() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            // Create the required related parent
            Account testAccount = [
                SELECT Id
                FROM Account
                WHERE Name = 'Test Carrier'
                LIMIT 1
            ];
            Life_Policy__c life = [
                SELECT Id
                FROM Life_Policy__c
                WHERE Name = 'test p'
                LIMIT 1
            ];

            // Create several test child objects referencing the policy
            Arrears__c arrears = new Arrears__c(
                Life_Policy__c = life.Id,
                Debt_Type__c = '1'
            );
            Loan__c loan = new Loan__c(Life_Policy__c = life.Id);
            Yield__c yield = new Yield__c(
                Life_Policy__c = life.Id,
                Name = 'Yield'
            );
            Policy_Coverage__c coverage = new Policy_Coverage__c(
                Life_Policy__c = life.Id,
                Name = 'Coverage'
            );

            insert new List<SObject>{ arrears, loan, yield, coverage };

            List<SObject> childrenToDelete = new List<SObject>{
                arrears,
                loan,
                yield,
                coverage,
                loan
            };

            MislakaBuilder builder = new MislakaBuilder();

            Test.startTest();
            builder.deleteRelatedPolicyChildren(new Set<Id>{ life.Id });
            Test.stopTest();
        }
    }

    @isTest
    static void testCreateAnnualDeposit() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.HafkadotShnatiyot wrapper = new MislakaWrapper.HafkadotShnatiyot();
                wrapper.TOTAL_HAFKADOT_PITZUIM_SHANA_NOCHECHIT = '4455';
                wrapper.TOTAL_HAFKADOT_MAAVID_TAGMULIM_SHANA_NOCHECHIT = '551';
                wrapper.TOTAL_HAFKADOT_OVED_TAGMULIM_SHANA_NOCHECHIT = '24';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Test.startTest();
                Annual_Deposits__c result = builder.createAnnualDeposit(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testCreateRetirementBalance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.YitraLefiGilPrisha wrapper = new MislakaWrapper.YitraLefiGilPrisha();
                wrapper.GIL_PRISHA = '67';
                wrapper.TOTAL_CHISACHON_MITZTABER_TZAFUY = '10000.0';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Test.stopTest();
                Retirement_Balance__c result = builder.createRetirementBalance(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals('67', result.Retirement_Age__c);
                System.assertEquals(
                    10000.0,
                    result.Expected_Total_Accumulated_Savings__c
                );
            }
        }
    }

    @isTest
    static void testCreateLoan() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.Halvaa wrapper = new MislakaWrapper.Halvaa();
                wrapper.YESH_HALVAA_BAMUTZAR = '1';
                wrapper.RAMAT_HALVAA = 'High';
                wrapper.SCHUM_HALVAA = '5000';
                wrapper.RIBIT = '3.2';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                policy.Has_Loan__c = false;
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Loan__c result = builder.createLoan(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals('High', result.Loan_Level__c);
                System.assertEquals(5000, result.Loan_Amount__c);
                System.assertEquals(3.2, result.Loan_Interest__c);
            }
        }
    }

    @isTest
    static void testCreateClaim() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PirteyTvia wrapper = new MislakaWrapper.PirteyTvia();
                wrapper.YESH_TVIA = '1';
                wrapper.MISPAR_TVIA_BE_YATZRAN = 'TV1234';
                wrapper.OFEN_TASHLUM = 'Once';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Claim__c result = builder.createClaim(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals('TV1234', result.Claim_Number__c);
                System.assertEquals('Once', result.Payment_Type__c);
            }
        }
    }

    @isTest
    static void testCreateKupa() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.Kupa wrapper = new MislakaWrapper.Kupa();
                wrapper.SUG_KUPA = 'Retirement';
                wrapper.SCHUM_KITZVAT_ZIKNA = '2500.45';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Kupa__c result = builder.createKupa(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals('Retirement', result.Kupa_Type__c);
                System.assertEquals(
                    2500.45,
                    result.Old_Age_Pension_incl_Future_Premiums__c
                );
            }
        }
    }

    @isTest
    static void testCreateYield() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.Tsua wrapper = new MislakaWrapper.Tsua();
                wrapper.SHEUR_TSUA_NETO = '5.22';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Yield__c result = builder.createYield(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals(
                    5.22,
                    result.Net_Return_Credited_From_StartofYear_Per__c
                );
            }
        }
    }

    @isTest
    static void testCreateCollection() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.NetuneiGvia wrapper = new MislakaWrapper.NetuneiGvia();
                wrapper.SHEM_MESHALEM = 'Payer Name';
                wrapper.CHODESH_YECHUS = '6';
                wrapper.YOM_GVIYA_BECHODESH = '15';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Collection__c result = builder.createCollection(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals('Payer Name', result.Payer_Name__c);
                System.assertEquals(6, result.Reference_Month_for_Frequency__c);
                System.assertEquals(
                    15,
                    result.Collection_Day_During_the_Month__c
                );
            }
        }
    }

    @isTest
    static void testCreateEmploymentDetail() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PirteiHaasaka wrapper = new MislakaWrapper.PirteiHaasaka();
                wrapper.KOD_CHISHUV_SACHAR_POLISA_O_HESHBON = 'SC1';
                wrapper.SACHAR_POLISA = '5000.99';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Test.startTest();
                Employment_Detail__c result = builder.createEmploymentDetail(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                Test.stopTest();
                System.assertEquals('SC1', result.Salary_Calculation_Code__c);
                System.assertEquals(5000.99, result.Salary_for_Policy__c);
            }
        }
    }

    @isTest
    static void testCreateDeposit() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PerutHafrashotLePolisa wrapper = new MislakaWrapper.PerutHafrashotLePolisa();
                wrapper.SUG_HAMAFKID = 'Self';
                wrapper.SUG_HAFRASHA = 'Employer';
                wrapper.ACHUZ_HAFRASHA = '8';
                wrapper.SCHUM_HAFRASHA = '900';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                Test.startTest();
                MislakaBuilder builder = new MislakaBuilder();
                Test.stopTest();
                Deposit__c result = builder.createDeposit(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                System.assertEquals('Self', result.Type_Of_Depositor__c);
                System.assertEquals('Employer', result.Contribution_Type__c);
                System.assertEquals(8, result.Deposit_Percentage_Per__c);
                System.assertEquals(900, result.Deposit_Amount_Cur__c);
            }
        }
    }

    @isTest
    static void testCreateInvestment() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PerutMasluleiHashkaa wrapper = new MislakaWrapper.PerutMasluleiHashkaa();
                wrapper.SHEM_MASLUL_HASHKAA = 'InvestFund A';
                wrapper.KOD_SUG_MASLUL = 'K01';
                wrapper.ACHUZ_HAFKADA_LEHASHKAA = '75';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Test.startTest();
                Investment_Route__c result = builder.createInvestment(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                Test.stopTest();
                System.assertEquals('InvestFund A', result.Name);
                System.assertEquals('K01', result.Route_Type__c);
                System.assertEquals(
                    75,
                    result.Percentage_Ongoing_Contribution_Per__c
                );
            }
        }
    }

    @isTest
    static void testCreateManagment() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PerutMivneDmeiNihul wrapper = new MislakaWrapper.PerutMivneDmeiNihul();
                wrapper.SUG_HOTZAA = 'FeeType1';
                wrapper.SHEUR_DMEI_NIHUL = '0.2';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Test.startTest();
                Management_Fee__c result = builder.createManagment(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                Test.stopTest();
                System.assertEquals('FeeType1', result.Type_of_Expense__c);
                System.assertEquals(0.2, result.Management_Fee_Rate__c);
            }
        }
    }

    @isTest
    static void testCreateBalance() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PerutYitrot wrapper = new MislakaWrapper.PerutYitrot();
                wrapper.KOD_SUG_ITRA = 'B01';
                wrapper.TOTAL_CHISACHON_MTZBR = '8800';

                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Test.startTest();
                Balance__c result = builder.createBalance(
                    wrapper,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                Test.stopTest();
                System.assertEquals('B01', result.Balance_Type_Code__c);
                System.assertEquals(
                    8800,
                    result.Total_Accumulated_Savings_Cur__c
                );
            }
        }
    }

    @isTest
    static void testCreateInput() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Contact insured = [
                    SELECT Id
                    FROM Contact
                    WHERE FirstName = 'test'
                    LIMIT 1
                ];
                Life_Policy__c policy = [
                    SELECT Id, Policy_Number__c
                    FROM Life_Policy__c
                    WHERE Name = 'test p'
                    LIMIT 1
                ];
                Load_Identifier__c log = [
                    SELECT Id, Potential__c, Event_Type__c
                    FROM Load_Identifier__c
                    WHERE Name = 'TestLoad'
                    LIMIT 1
                ];
                Account acc = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Household'
                    LIMIT 1
                ];
                Account carrier = [
                    SELECT Id
                    FROM Account
                    WHERE Name = 'Test Carrier'
                    LIMIT 1
                ];

                MislakaBuilder builder = new MislakaBuilder();
                Test.startTest();
                Input_From_External_System__c result = builder.createInput(
                    log.Id,
                    policy,
                    acc,
                    insured,
                    carrier,
                    log
                );
                Test.stopTest();
                System.assertEquals(policy.Id, result.Life_Policy__c);
                System.assertEquals(log.Id, result.Load_Identifier_Lookup__c);
                System.assertEquals(acc.Id, result.Household__c);
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Sentinel-expansion tests (Issue 2)
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * setStringFields must skip all PARSER_SENTINELS, not just 'Unknown'.
     * Restricted picklists like Gender__c and Marital_Status__c reject values
     * like 'N/A', 'None', 'null', 'undefined', '-' with
     * INVALID_OR_NULL_FOR_RESTRICTED_PICKLIST, crashing the Contact insert and
     * cascading FK errors onto every child row. Null is the correct value.
     */
    @isTest
    static void testCreateContact_sentinelValuesLeavePicklistFieldsNull() {
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        System.runAs(users[0]) {
            Account acc = [
                SELECT Id
                FROM Account
                WHERE Name = 'Test Household'
                LIMIT 1
            ];
            MislakaBuilder builder = new MislakaBuilder();

            List<String> sentinels = new List<String>{
                'Unknown', 'unknown', 'UNKNOWN',
                'N/A', 'n/a', 'NA', 'na',
                'None', 'none', 'NONE',
                'null', 'NULL',
                'undefined', 'UNDEFINED',
                '-', '--', '---'
            };

            for (String sentinel : sentinels) {
                MislakaWrapper.YeshutLakoach lakoach = new MislakaWrapper.YeshutLakoach();
                lakoach.MISPAR_ZIHUY_LAKOACH = '123456789';
                lakoach.SHEM_PRATI = 'Test';
                lakoach.SHEM_MISHPACHA = 'Sentinel';
                lakoach.MIN = sentinel;               // → Gender__c (restricted)
                lakoach.MATZAV_MISHPACHTI = sentinel; // → Marital_Status__c (restricted)

                Contact c = builder.createContact(lakoach, acc);

                System.assertEquals(
                    null,
                    c.Gender__c,
                    'Gender__c must be null for sentinel "' + sentinel + '"'
                );
                System.assertEquals(
                    null,
                    c.Marital_Status__c,
                    'Marital_Status__c must be null for sentinel "' + sentinel + '"'
                );
            }

            // Sanity: a real valid value IS written through
            MislakaWrapper.YeshutLakoach validLakoach = new MislakaWrapper.YeshutLakoach();
            validLakoach.MISPAR_ZIHUY_LAKOACH = '123456789';
            validLakoach.SHEM_PRATI = 'Real';
            validLakoach.SHEM_MISHPACHA = 'Value';
            validLakoach.MATZAV_MISHPACHTI = '2'; // valid Marital_Status__c value
            Contact realContact = builder.createContact(validLakoach, acc);
            System.assertEquals(
                '2',
                realContact.Marital_Status__c,
                'A valid picklist value must still be written through'
            );
        }
    }
}