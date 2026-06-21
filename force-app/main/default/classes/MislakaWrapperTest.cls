@isTest
public class MislakaWrapperTest {
    @isTest
    static void testYeshutLakoachCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create an instance of YeshutLakoach and populate fields
                MislakaWrapper.YeshutLakoach customer = new MislakaWrapper.YeshutLakoach();
                customer.SUG_MEZAHE_LAKOACH = 'Individual';
                customer.MISPAR_ZIHUY_LAKOACH = '123456789';
                customer.SHEM_PRATI = 'John';
                customer.SHEM_MISHPACHA_KODEM = 'Doe';
                customer.SHEM_MISHPACHA = 'Smith';
                customer.MIN = 'Male';
                customer.TAARICH_LEYDA = '1985-06-15';
                customer.PTIRA = 'No';
                customer.TAARICH_PTIRA = null;
                customer.MATZAV_MISHPACHTI = 'Married';
                customer.ERETZ = 'Israel';
                customer.SHEM_YISHUV = 'Tel Aviv';
                customer.SEMEL_YESHUV = '1234';
                customer.SHEM_RECHOV = 'Herzl Street';
                customer.MISPAR_BAIT = '12';
                customer.MISPAR_KNISA = '1';
                customer.MISPAR_DIRA = '3';
                customer.MIKUD = '654321';
                customer.TA_DOAR = '11111';
                customer.MISPAR_TELEPHONE_KAVI = '03-1234567';
                customer.MISPAR_SHLUCHA = '03-9876543';
                customer.MISPAR_CELLULARI = '052-7654321';
                customer.MISPAR_FAX = '03-1112223';
                customer.E_MAIL = 'john.smith@example.com';
                customer.HEAROT = 'No additional remarks';
                customer.MISPAR_YELADIM = '2';

                // Assertions to validate object creation
                System.assertEquals('Individual', customer.SUG_MEZAHE_LAKOACH);
                System.assertEquals('123456789', customer.MISPAR_ZIHUY_LAKOACH);
                System.assertEquals('John', customer.SHEM_PRATI);
                System.assertEquals('Doe', customer.SHEM_MISHPACHA_KODEM);
                System.assertEquals('Smith', customer.SHEM_MISHPACHA);
                System.assertEquals('Male', customer.MIN);
                System.assertEquals('1985-06-15', customer.TAARICH_LEYDA);
                System.assertEquals('No', customer.PTIRA);
                System.assertEquals(null, customer.TAARICH_PTIRA);
                System.assertEquals('Married', customer.MATZAV_MISHPACHTI);
                System.assertEquals('Israel', customer.ERETZ);
                System.assertEquals('Tel Aviv', customer.SHEM_YISHUV);
                System.assertEquals('1234', customer.SEMEL_YESHUV);
                System.assertEquals('Herzl Street', customer.SHEM_RECHOV);
                System.assertEquals('12', customer.MISPAR_BAIT);
                System.assertEquals('1', customer.MISPAR_KNISA);
                System.assertEquals('3', customer.MISPAR_DIRA);
                System.assertEquals('654321', customer.MIKUD);
                System.assertEquals('11111', customer.TA_DOAR);
                System.assertEquals(
                    '03-1234567',
                    customer.MISPAR_TELEPHONE_KAVI
                );
                System.assertEquals('03-9876543', customer.MISPAR_SHLUCHA);
                System.assertEquals('052-7654321', customer.MISPAR_CELLULARI);
                System.assertEquals('03-1112223', customer.MISPAR_FAX);
                System.assertEquals('john.smith@example.com', customer.E_MAIL);
                System.assertEquals('No additional remarks', customer.HEAROT);
                System.assertEquals('2', customer.MISPAR_YELADIM);
            }
        }
    }

    @isTest
    static void testYeshutMaasikCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create an instance of YeshutMaasik
                MislakaWrapper.YeshutMaasik maasik = new MislakaWrapper.YeshutMaasik();
                maasik.MPR_MAASIK_BE_YATZRAN = '12345';
                maasik.SUG_MEZAHE_MAASIK = 'Type A';
                maasik.MISPAR_MEZAHE_MAASIK = '987654321';
                maasik.MISPAR_TIK_NIKUIIM = '56789';
                maasik.SHEM_MAASIK = 'Test Employer';
                maasik.ERETZ = 'Israel';
                maasik.SHEM_YISHUV = 'Tel Aviv';
                maasik.SEMEL_YESHUV = '123';
                maasik.SHEM_RECHOV = 'Herzl';
                maasik.MISPAR_BAIT = '12';
                maasik.MISPAR_KNISA = '3';
                maasik.MISPAR_DIRA = '5';
                maasik.MIKUD = '54321';
                maasik.TA_DOAR = '67890';
                maasik.MISPAR_TELEPHONE_KAVI = '03-1234567';
                maasik.MISPAR_SHLUCHA = '123456789';
                maasik.MISPAR_CELLULARI = '052-9876543';
                maasik.MISPAR_FAX = '03-7654321';
                maasik.E_MAIL = 'test@example.com';
                maasik.HEAROT = 'No remarks';

                // Assertions to verify data integrity
                System.assertEquals('12345', maasik.MPR_MAASIK_BE_YATZRAN);
                System.assertEquals('Type A', maasik.SUG_MEZAHE_MAASIK);
                System.assertEquals('987654321', maasik.MISPAR_MEZAHE_MAASIK);
                System.assertEquals('56789', maasik.MISPAR_TIK_NIKUIIM);
                System.assertEquals('Test Employer', maasik.SHEM_MAASIK);
                System.assertEquals('Israel', maasik.ERETZ);
                System.assertEquals('Tel Aviv', maasik.SHEM_YISHUV);
                System.assertEquals('123', maasik.SEMEL_YESHUV);
                System.assertEquals('Herzl', maasik.SHEM_RECHOV);
                System.assertEquals('12', maasik.MISPAR_BAIT);
                System.assertEquals('3', maasik.MISPAR_KNISA);
                System.assertEquals('5', maasik.MISPAR_DIRA);
                System.assertEquals('54321', maasik.MIKUD);
                System.assertEquals('67890', maasik.TA_DOAR);
                System.assertEquals('03-1234567', maasik.MISPAR_TELEPHONE_KAVI);
                System.assertEquals('123456789', maasik.MISPAR_SHLUCHA);
                System.assertEquals('052-9876543', maasik.MISPAR_CELLULARI);
                System.assertEquals('03-7654321', maasik.MISPAR_FAX);
                System.assertEquals('test@example.com', maasik.E_MAIL);
                System.assertEquals('No remarks', maasik.HEAROT);
            }
        }
    }

    @isTest
    static void testTsuaCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create an instance of Tsua
                MislakaWrapper.Tsua tsua = new MislakaWrapper.Tsua();
                tsua.SHEUR_TSUA_NETO = '5.2%';
                tsua.SHEUR_TSUA_BRUTO_CHS_1 = '6.1%';
                tsua.SHEUR_TSUA_MOVTACHAT_MEYOADOT = '4.8%';
                tsua.REVACH_HEFSED_BENIKOI_HOZAHOT = '10,000';
                tsua.SIMAN_REVACH_HEFSED = '+';
                tsua.ACHUZ_TSUA_BRUTO_CHS_2 = '5.9%';

                // Assertions to verify data integrity
                System.assertEquals('5.2%', tsua.SHEUR_TSUA_NETO);
                System.assertEquals('6.1%', tsua.SHEUR_TSUA_BRUTO_CHS_1);
                System.assertEquals('4.8%', tsua.SHEUR_TSUA_MOVTACHAT_MEYOADOT);
                System.assertEquals(
                    '10,000',
                    tsua.REVACH_HEFSED_BENIKOI_HOZAHOT
                );
                System.assertEquals('+', tsua.SIMAN_REVACH_HEFSED);
                System.assertEquals('5.9%', tsua.ACHUZ_TSUA_BRUTO_CHS_2);
            }
        }
    }

    @isTest
    static void testHalvaaCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.Halvaa halvaa = new MislakaWrapper.Halvaa();
                halvaa.YESH_HALVAA_BAMUTZAR = 'Yes';
                halvaa.RAMAT_HALVAA = 'High';
                halvaa.MISDAR_SIDURI_SHEL_HAHALVAA = '1';
                halvaa.SCHUM_HALVAA = '10000';
                halvaa.TAARICH_KABALAT_HALVAA = '2024-01-01';
                halvaa.TAARICH_SIYUM_HALVAA = '2030-12-31';
                halvaa.YITRAT_HALVAA = '5000';
                halvaa.TKUFAT_HALVAA = '6 Years';
                halvaa.RIBIT = '3.5%';
                halvaa.SUG_RIBIT = 'Fixed';
                halvaa.SUG_HATZNMADA = 'CPI-Linked';
                halvaa.TADIRUT_HECHZER_HALVAA = 'Monthly';
                halvaa.SUG_HECHZER = 'Equal Payments';
                halvaa.SCHUM_HECHZER_TKUFATI = '500';

                System.assertEquals('Yes', halvaa.YESH_HALVAA_BAMUTZAR);
                System.assertEquals('High', halvaa.RAMAT_HALVAA);
                System.assertEquals('1', halvaa.MISDAR_SIDURI_SHEL_HAHALVAA);
                System.assertEquals('10000', halvaa.SCHUM_HALVAA);
                System.assertEquals(
                    '2024-01-01',
                    halvaa.TAARICH_KABALAT_HALVAA
                );
                System.assertEquals('2030-12-31', halvaa.TAARICH_SIYUM_HALVAA);
                System.assertEquals('5000', halvaa.YITRAT_HALVAA);
                System.assertEquals('6 Years', halvaa.TKUFAT_HALVAA);
                System.assertEquals('3.5%', halvaa.RIBIT);
                System.assertEquals('Fixed', halvaa.SUG_RIBIT);
                System.assertEquals('CPI-Linked', halvaa.SUG_HATZNMADA);
                System.assertEquals('Monthly', halvaa.TADIRUT_HECHZER_HALVAA);
                System.assertEquals('Equal Payments', halvaa.SUG_HECHZER);
                System.assertEquals('500', halvaa.SCHUM_HECHZER_TKUFATI);
            }
        }
    }

    @isTest
    static void testPirteyTviaCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PirteyTvia pTvia = new MislakaWrapper.PirteyTvia();
                pTvia.YESH_TVIA = 'Yes';
                pTvia.MISPAR_TVIA_BE_YATZRAN = 'T-12345';
                pTvia.MISPAR_KISUI_BE_YATZRAN = 'K-56789';
                pTvia.SHEM_KISUI_BE_YATZRAN = 'Full Coverage';
                pTvia.SUG_HATVIAA = 'Medical';
                pTvia.OFEN_TASHLUM = 'One-Time';
                pTvia.KOD_STATUS_TVIAA = 'Approved';
                pTvia.TAARICH_STATUS_TVIA = '2024-02-25';
                pTvia.TAARICH_TECHILAT_TASHLUM = '2024-03-01';
                pTvia.ACHUZ_MEUSHAR_O_K_A_SHICHRUR = '80%';
                pTvia.SCHUM_TVIA_MEUSHAR = '20000';
                pTvia.ACHUZ_NECHUT = '10%';

                System.assertEquals('Yes', pTvia.YESH_TVIA);
                System.assertEquals('T-12345', pTvia.MISPAR_TVIA_BE_YATZRAN);
                System.assertEquals('K-56789', pTvia.MISPAR_KISUI_BE_YATZRAN);
                System.assertEquals(
                    'Full Coverage',
                    pTvia.SHEM_KISUI_BE_YATZRAN
                );
                System.assertEquals('Medical', pTvia.SUG_HATVIAA);
                System.assertEquals('One-Time', pTvia.OFEN_TASHLUM);
                System.assertEquals('Approved', pTvia.KOD_STATUS_TVIAA);
                System.assertEquals('2024-02-25', pTvia.TAARICH_STATUS_TVIA);
                System.assertEquals(
                    '2024-03-01',
                    pTvia.TAARICH_TECHILAT_TASHLUM
                );
                System.assertEquals('80%', pTvia.ACHUZ_MEUSHAR_O_K_A_SHICHRUR);
                System.assertEquals('20000', pTvia.SCHUM_TVIA_MEUSHAR);
                System.assertEquals('10%', pTvia.ACHUZ_NECHUT);
            }
        }
    }

    @isTest
    static void testPerutMitryotCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.PerutMitryot perut = new MislakaWrapper.PerutMitryot();
                perut.KAYAM_KISUY_BITUCHI_COLECTIVI_LEAMITIM = 'Yes';
                perut.SHEM_MEVATACHAT = 'Insurance Company A';
                perut.TAARICH_TCHILAT_HABITUACH = '2024-01-01';
                perut.TAARICH_TOM_TKUFAT_HABITUAH = '2030-12-31';
                perut.KOD_SUG_MUTZAR_BITUACH = 'Life Insurance';
                perut.SCHUM_BITUACH = '500,000';
                perut.ALUT_KISUI = 'Comprehensive';
                perut.MESHALEM_DMEI_HABITUAH = 'Employer';
                perut.HAIM_NECHTAM_TOFES_HITZTARFUT = 'Yes';
                perut.TADIRUT_HATSHLUM = 'Monthly';

                System.assertEquals(
                    'Yes',
                    perut.KAYAM_KISUY_BITUCHI_COLECTIVI_LEAMITIM
                );
                System.assertEquals(
                    'Insurance Company A',
                    perut.SHEM_MEVATACHAT
                );
                System.assertEquals(
                    '2024-01-01',
                    perut.TAARICH_TCHILAT_HABITUACH
                );
                System.assertEquals(
                    '2030-12-31',
                    perut.TAARICH_TOM_TKUFAT_HABITUAH
                );
                System.assertEquals(
                    'Life Insurance',
                    perut.KOD_SUG_MUTZAR_BITUACH
                );
                System.assertEquals('500,000', perut.SCHUM_BITUACH);
                System.assertEquals('Comprehensive', perut.ALUT_KISUI);
                System.assertEquals('Employer', perut.MESHALEM_DMEI_HABITUAH);
                System.assertEquals('Yes', perut.HAIM_NECHTAM_TOFES_HITZTARFUT);
                System.assertEquals('Monthly', perut.TADIRUT_HATSHLUM);
            }
        }
    }

    @isTest
    static void testYitraLefiGilPrishaCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.YitraLefiGilPrisha yitra = new MislakaWrapper.YitraLefiGilPrisha();
                yitra.GIL_PRISHA = '67';
                yitra.TOTAL_CHISACHON_MITZTABER_TZAFUY = '200,000';
                yitra.TZVIRAT_CHISACHON_CHAZUYA_LELO_PREMIYOT = '180,000';
                yitra.MEKADEM_MOVTACH_LEPRISHA = '1.5';
                yitra.MEKADEM_HAVTACHST_TOCHELET = '1.2';
                yitra.MEKADEM_HAVTACHST_TOCHELETPRISHA = '1.1';
                yitra.SHEM_MASLOL = 'Standard';
                yitra.MEKADEM_HAVTACHAT_TSUA = '2.5%';
                yitra.MEKADEM_HAVTACHAT_TSUATKUFA = '2.3%';
                yitra.TKUFAT_HAGBALA_BESHANIM = '20';
                yitra.TOCHELET_MASHPIA_KITZBA = 'High';
                yitra.TSUA_MASHPIA_KITZBA = 'Medium';
                yitra.SHEUR_PNS_ZIKNA_TZFUYA = '70%';

                MislakaWrapper.Kupa kupa1 = new MislakaWrapper.Kupa();
                kupa1.SUG_KUPA = 'Pension Fund';
                kupa1.SCHUM_KITZVAT_ZIKNA = '2000';

                MislakaWrapper.Kupa kupa2 = new MislakaWrapper.Kupa();
                kupa2.SUG_KUPA = 'Provident Fund';
                kupa2.SCHUM_KITZVAT_ZIKNA = '1800';

                yitra.Kupa = new List<MislakaWrapper.Kupa>{ kupa1, kupa2 };

                System.assertEquals('67', yitra.GIL_PRISHA);
                System.assertEquals(
                    '200,000',
                    yitra.TOTAL_CHISACHON_MITZTABER_TZAFUY
                );
                System.assertEquals(
                    '180,000',
                    yitra.TZVIRAT_CHISACHON_CHAZUYA_LELO_PREMIYOT
                );
                System.assertEquals('1.5', yitra.MEKADEM_MOVTACH_LEPRISHA);
                System.assertEquals('1.2', yitra.MEKADEM_HAVTACHST_TOCHELET);
                System.assertEquals(
                    '1.1',
                    yitra.MEKADEM_HAVTACHST_TOCHELETPRISHA
                );
                System.assertEquals('Standard', yitra.SHEM_MASLOL);
                System.assertEquals('2.5%', yitra.MEKADEM_HAVTACHAT_TSUA);
                System.assertEquals('2.3%', yitra.MEKADEM_HAVTACHAT_TSUATKUFA);
                System.assertEquals('20', yitra.TKUFAT_HAGBALA_BESHANIM);
                System.assertEquals('High', yitra.TOCHELET_MASHPIA_KITZBA);
                System.assertEquals('Medium', yitra.TSUA_MASHPIA_KITZBA);
                System.assertEquals('70%', yitra.SHEUR_PNS_ZIKNA_TZFUYA);

                System.assertEquals(2, yitra.Kupa.size());
                System.assertEquals('Pension Fund', yitra.Kupa[0].SUG_KUPA);
                System.assertEquals('2000', yitra.Kupa[0].SCHUM_KITZVAT_ZIKNA);
                System.assertEquals('Provident Fund', yitra.Kupa[1].SUG_KUPA);
                System.assertEquals('1800', yitra.Kupa[1].SCHUM_KITZVAT_ZIKNA);
            }
        }
    }

    @isTest
    static void testKupaCreation() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                MislakaWrapper.Kupa kupa = new MislakaWrapper.Kupa();
                kupa.SUG_KUPA = 'Pension Fund';
                kupa.SCHUM_KITZVAT_ZIKNA = '2000';
                kupa.KITZVAT_HODSHIT_TZFUYA = '1800';
                kupa.ACHUZ_TSUA_BATACHAZIT = '5%';
                kupa.TOTAL_ITRA_TZFUYA_MECHUSHAV_LEHON_IM_PREMIOT = '100,000';
                kupa.TZVIRAT_CHISACHON_TZFUYA_LEHON_LELO_PREMIYOT = '90,000';
                kupa.TOTAL_SCHUM_MTZBR_TZAFUY_LEGIL_PRISHA_MECHUSHAV_LEKITZBA_IM_PREMIYOT = '120,000';
                kupa.TOTAL_SCHUM_MITZVTABER_TZFUY_LEGIL_PRISHA_MECHUSHAV_HAMEYOAD_LEKITZBA_LELO_PREMIYOT = '110,000';

                System.assertEquals('Pension Fund', kupa.SUG_KUPA);
                System.assertEquals('2000', kupa.SCHUM_KITZVAT_ZIKNA);
                System.assertEquals('1800', kupa.KITZVAT_HODSHIT_TZFUYA);
                System.assertEquals('5%', kupa.ACHUZ_TSUA_BATACHAZIT);
                System.assertEquals(
                    '100,000',
                    kupa.TOTAL_ITRA_TZFUYA_MECHUSHAV_LEHON_IM_PREMIOT
                );
                System.assertEquals(
                    '90,000',
                    kupa.TZVIRAT_CHISACHON_TZFUYA_LEHON_LELO_PREMIYOT
                );
                System.assertEquals(
                    '120,000',
                    kupa.TOTAL_SCHUM_MTZBR_TZAFUY_LEGIL_PRISHA_MECHUSHAV_LEKITZBA_IM_PREMIYOT
                );
                System.assertEquals(
                    '110,000',
                    kupa.TOTAL_SCHUM_MITZVTABER_TZFUY_LEGIL_PRISHA_MECHUSHAV_HAMEYOAD_LEKITZBA_LELO_PREMIYOT
                );
            }
        }
    }

    @IsTest
    static void testParse() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Create a sample JSON string
                String jsonString = '{"mislakaNumber":"51-SDf","loadId":"1d1asd1sa51ds5a1"}';

                // Call the method
                Test.startTest();
                MislakaWrapper result = MislakaWrapper.parse(jsonString);
                Test.stopTest();

                // Validate the result
                System.assertNotEquals(
                    null,
                    result,
                    'Parsed object should not be null'
                );
                System.assertEquals(
                    '51-SDf',
                    result.mislakaNumber,
                    'Field1 should match the expected value'
                );
                System.assertEquals(
                    '1d1asd1sa51ds5a1',
                    result.loadId,
                    'Field2 should match the expected value'
                );
            }
        }
    }

    @IsTest
    static void testGetProductRecordTypeId_ValidType() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Mock the Schema data
                Test.startTest();
                Id recordTypeId = MislakaWrapper.getProductRecordTypeId('1'); // Assuming '1' exists in the map
                Test.stopTest();

                // Validate the result
                System.assertNotEquals(
                    null,
                    recordTypeId,
                    'RecordTypeId should not be null for valid product type'
                );
            }
        }
    }

    @IsTest
    static void testGetProductRecordTypeId_InvalidType() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                try {
                    Test.startTest();
                    MislakaWrapper.getProductRecordTypeId('99'); // Invalid product type
                    Test.stopTest();
                } catch (IllegalArgumentException e) {
                    System.assertEquals(
                        'Invalid product type: 99',
                        e.getMessage()
                    );
                }
            }
        }
    }

    @IsTest
    static void testGetProductRecordTypeId_RecordTypeNotFound() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                // Assuming we pass a valid product type but no matching RecordType exists
                try {
                    Test.startTest();
                    MislakaWrapper.getProductRecordTypeId('6'); // Modify as needed
                    Test.stopTest();
                } catch (IllegalArgumentException e) {
                    System.assert(
                        e.getMessage().contains('Record type not found'),
                        'Exception should indicate missing record type'
                    );
                }
            }
        }
    }
}