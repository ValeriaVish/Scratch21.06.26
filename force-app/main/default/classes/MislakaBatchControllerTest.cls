@isTest
private class MislakaBatchControllerTest {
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
                // Create a test Account (Carrier) with Insurance_Companies Record Type for lookup filter
                Account carrier = new Account(
                    Name = 'Test Carrier',
                    RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                        .get('Insurance_Companies')
                        .getRecordTypeId(),
                    Carrier_Email__c = 'test@carrier.com',
                    Mobile_Phone__c = '0500000000',
                    Vat_Number__c = '123456789'
                );
                insert carrier;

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
                    Policy_Number__c = '321315',
                    Source__c = 'Mislaka'
                );
                insert life;

                // Create Account/Contact with expected external IDs for batch tests
                Account household = new Account(
                    Name = 'Test Household',
                    RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                        .get('Household')
                        .getRecordTypeId(),
                    Batch_External_ID__c = '123456789',
                    National_ID__c = '123456789'
                );
                insert household;

                Account household2 = new Account(
                    Name = 'Test Household 2',
                    RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                        .get('Household')
                        .getRecordTypeId(),
                    Batch_External_ID__c = '123456788',
                    National_ID__c = '123456788'
                );
                insert household2;

                Contact insured = new Contact(
                    LastName = 'Test Insured',
                    AccountId = household.Id,
                    Batch_External_ID__c = '123456789',
                    National_ID__c = '123456789'
                );
                insert insured;

                Contact insured2 = new Contact(
                    LastName = 'Test Insured 2',
                    AccountId = household2.Id,
                    Batch_External_ID__c = '123456788',
                    National_ID__c = '123456788'
                );
                insert insured2;

                // For testBatchJobExecution_Mislaka2100 test
                Account household3 = new Account(
                    Name = 'Test Household 2100',
                    RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                        .get('Household')
                        .getRecordTypeId(),
                    Batch_External_ID__c = '987654321',
                    National_ID__c = '987654321'
                );
                insert household3;

                Contact insured3 = new Contact(
                    LastName = 'Test Insured 2100',
                    AccountId = household3.Id,
                    Batch_External_ID__c = '987654321',
                    National_ID__c = '987654321'
                );
                insert insured3;
            }
        }
    }

    @isTest
    static void testBatchJobExecution() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];

            // Retrieve test data BEFORE System.runAs to ensure admin permissions
            Account carrier = [
                SELECT Id
                FROM Account
                WHERE Name = 'Test Carrier'
                LIMIT 1
            ];
            Load_Identifier__c loadId = [
                SELECT Id
                FROM Load_Identifier__c
                WHERE Name = 'TestLoad'
                LIMIT 1
            ];

            Load_Identifier__c loadIdFinance = [
                SELECT Id
                FROM Load_Identifier__c
                WHERE Name = 'loadIdFinance'
                LIMIT 1
            ];

            // Create mock payload again since static variables are not preserved across transactions
            MislakaWrapper payload1 = new MislakaWrapper();
            payload1.loadId = loadIdFinance.Id;
            payload1.mislakaNumber = '12345';
            payload1.productType = '2';
            payload1.policies = new List<MislakaWrapper.policy>();

            MislakaWrapper payload = new MislakaWrapper();
            payload.loadId = loadId.Id;
            payload.mislakaNumber = '12345';
            payload.productType = '2';
            payload.policies = new List<MislakaWrapper.policy>();

            MislakaWrapper.YeshutMaasik maasik = new MislakaWrapper.YeshutMaasik();
            maasik.MPR_MAASIK_BE_YATZRAN = '2123112';
            maasik.MPR_MAASIK_BE_YATZRAN = '2';
            maasik.MPR_MAASIK_BE_YATZRAN = '208496635';
            maasik.SHEM_MAASIK = 'מעסיק בדיקה';

            MislakaWrapper.policy policy1 = new MislakaWrapper.policy();
            policy1.YeshutMaasik = new List<MislakaWrapper.YeshutMaasik>();
            policy1.YeshutMaasik.add(maasik);
            policy1.MISPAR_POLISA_O_HESHBON = '121215';
            policy1.MISPAR_POLISA_NAKI = '121215';
            policy1.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
            policy1.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456789';

            MislakaWrapper.Tsua tsua = new MislakaWrapper.Tsua();
            tsua.SHEUR_TSUA_NETO = '5.2';
            tsua.SHEUR_TSUA_BRUTO_CHS_1 = '6.1';
            tsua.SHEUR_TSUA_MOVTACHAT_MEYOADOT = '4.8';
            tsua.REVACH_HEFSED_BENIKOI_HOZAHOT = '10000';
            tsua.SIMAN_REVACH_HEFSED = '';
            tsua.ACHUZ_TSUA_BRUTO_CHS_2 = '5.9';
            policy1.Tsua = tsua;

            List<MislakaWrapper.Halvaa> loanList = new List<MislakaWrapper.Halvaa>();
            MislakaWrapper.Halvaa halvaa = new MislakaWrapper.Halvaa();
            halvaa.YESH_HALVAA_BAMUTZAR = '1';
            halvaa.RAMAT_HALVAA = '2';
            halvaa.MISDAR_SIDURI_SHEL_HAHALVAA = '1';
            halvaa.SCHUM_HALVAA = '10000';
            halvaa.TAARICH_KABALAT_HALVAA = '2024-01-01';
            halvaa.TAARICH_SIYUM_HALVAA = '2030-12-31';
            halvaa.YITRAT_HALVAA = '5000';
            halvaa.TKUFAT_HALVAA = '1';
            halvaa.RIBIT = '3.5';
            halvaa.SUG_RIBIT = '2';
            halvaa.SUG_HATZNMADA = '2';
            halvaa.TADIRUT_HECHZER_HALVAA = '1';
            halvaa.SUG_HECHZER = '1';
            halvaa.SCHUM_HECHZER_TKUFATI = '500';
            loanList.add(halvaa);
            policy1.Halvaa = loanList;

            List<MislakaWrapper.PirteyTvia> claimList = new List<MislakaWrapper.PirteyTvia>();
            MislakaWrapper.PirteyTvia pTvia = new MislakaWrapper.PirteyTvia();
            pTvia.YESH_TVIA = '1';
            pTvia.MISPAR_TVIA_BE_YATZRAN = '500051123';
            pTvia.MISPAR_KISUI_BE_YATZRAN = '500051123';
            pTvia.SHEM_KISUI_BE_YATZRAN = 'כיסוי ביטוחי';
            pTvia.SUG_HATVIAA = '1';
            pTvia.OFEN_TASHLUM = '1';
            pTvia.KOD_STATUS_TVIAA = '1';
            pTvia.TAARICH_STATUS_TVIA = '2024-02-25';
            pTvia.TAARICH_TECHILAT_TASHLUM = '2024-03-01';
            pTvia.ACHUZ_MEUSHAR_O_K_A_SHICHRUR = '10';
            pTvia.SCHUM_TVIA_MEUSHAR = '20000';
            pTvia.ACHUZ_NECHUT = '10';
            claimList.add(pTvia);
            policy1.PirteyTvia = claimList;

            List<MislakaWrapper.PerutMitryot> perutMitryotList = new List<MislakaWrapper.PerutMitryot>();
            MislakaWrapper.PerutMitryot perutMitryot = new MislakaWrapper.PerutMitryot();
            perutMitryot.KAYAM_KISUY_BITUCHI_COLECTIVI_LEAMITIM = '1';
            perutMitryot.SHEM_MEVATACHAT = 'test company';
            perutMitryot.TAARICH_TCHILAT_HABITUACH = '2025-01-01';
            perutMitryot.TAARICH_TOM_TKUFAT_HABITUAH = '2025-02-02';
            perutMitryot.KOD_SUG_MUTZAR_BITUACH = '1';
            perutMitryot.SCHUM_BITUACH = '500';
            perutMitryot.ALUT_KISUI = '135';
            perutMitryot.MESHALEM_DMEI_HABITUAH = '1';
            perutMitryot.HAIM_NECHTAM_TOFES_HITZTARFUT = '1';
            perutMitryot.TADIRUT_HATSHLUM = '1';
            policy1.PerutMitryot = perutMitryotList;

            // Create main PirteiHafkadaAchrona object
            List<MislakaWrapper.PerutPirteiHafkadaAchrona> pirteiHafkadaList = new List<MislakaWrapper.PerutPirteiHafkadaAchrona>();
            MislakaWrapper.PerutPirteiHafkadaAchrona pirteiHafkada = new MislakaWrapper.PerutPirteiHafkadaAchrona();
            pirteiHafkada.TAARICH_HAFKADA_ACHARON = '2025-03-01';
            pirteiHafkada.TOTAL_HAFKADA = '1000';
            pirteiHafkada.HAFKADA_LEHISCHON_A = '400';
            pirteiHafkada.HAFKADA_LEHISCHON_B = '600';
            pirteiHafkada.TAARICH_ERECH_HAFKADA = '2025-03-15';
            pirteiHafkada.SUG_HAFKADA = '1';
            pirteiHafkada.TOTAL_HAFKADA_ACHRONA = '1000';

            // Create list and one sample PerutHafkadaAchrona item
            List<MislakaWrapper.PerutHafkadaAchrona> perutHafkadaList = new List<MislakaWrapper.PerutHafkadaAchrona>();
            MislakaWrapper.PerutHafkadaAchrona perutHafkada = new MislakaWrapper.PerutHafkadaAchrona();
            perutHafkada.KOD_SUG_HAFKADA = '1';
            perutHafkada.SUG_HAFRASHA = '1';
            perutHafkada.SUG_MAFKID = '1';
            perutHafkada.SACHAR_BERAMAT_HAFKADA = '10000';
            perutHafkada.SCHUM_HAFKADA_SHESHULAM = '600';
            perutHafkada.CHODESH_SACHAR = '2025-02';

            // Add to list
            perutHafkadaList.add(perutHafkada);

            // Assign list to main object
            pirteiHafkada.PerutHafkadaAchrona = perutHafkadaList;

            pirteiHafkadaList.add(pirteiHafkada);
            policy1.PerutPirteiHafkadaAchrona = pirteiHafkadaList;

            // Create list to hold PerutHafkadotMetchilatShana records
            List<MislakaWrapper.PerutHafkadotMetchilatShana> hafkadotList = new List<MislakaWrapper.PerutHafkadotMetchilatShana>();

            // Create and populate a single PerutHafkadotMetchilatShana record
            MislakaWrapper.PerutHafkadotMetchilatShana hafkadaTechilatShana = new MislakaWrapper.PerutHafkadotMetchilatShana();
            hafkadaTechilatShana.TAARICH_ERECH_HAFKADA = '2025-01-15';
            hafkadaTechilatShana.KOD_SUG_HAFKADA = '1';
            hafkadaTechilatShana.SUG_HAFRASHA = '2';
            hafkadaTechilatShana.SUG_MAFKID = '1';
            hafkadaTechilatShana.SCHUM_HAFKADA_SHESHULAM = '850';
            hafkadaTechilatShana.SACHAR_BERAMAT_HAFKADA = '9500';
            hafkadaTechilatShana.CHODESH_SACHAR = '2025-01-01';
            hafkadaTechilatShana.ZMAN_PERAON = '1';
            hafkadaTechilatShana.KOD_MEZAHE_KOPA_MAAVIRA = '001';
            hafkadaTechilatShana.SHEM_KOPA_MAAVIRA = 'מנורה מבטחים';
            hafkadaTechilatShana.MOED_KOVEA_NIUD = '2025-12-31';

            // Add to list
            hafkadotList.add(hafkadaTechilatShana);
            policy1.PerutHafkadotMetchilatShana = hafkadotList;

            List<MislakaWrapper.HafkadotShnatiyot> hafkadotShnatiyotList = new List<MislakaWrapper.HafkadotShnatiyot>();

            MislakaWrapper.HafkadotShnatiyot hafkadotShnatiyot = new MislakaWrapper.HafkadotShnatiyot();
            hafkadotShnatiyot.TOTAL_HAFKADOT_OVED_TAGMULIM_SHANA_NOCHECHIT = '12000';
            hafkadotShnatiyot.TOTAL_HAFKADOT_MAAVID_TAGMULIM_SHANA_NOCHECHIT = '18000';
            hafkadotShnatiyot.TOTAL_HAFKADOT_PITZUIM_SHANA_NOCHECHIT = '5000';
            hafkadotShnatiyotList.add(hafkadotShnatiyot);
            policy1.hafkadotShnatiyot = hafkadotShnatiyotList;

            List<MislakaWrapper.MeshichaNiud> meshichaNiudList = new List<MislakaWrapper.MeshichaNiud>();

            MislakaWrapper.MeshichaNiud meshichaNiud = new MislakaWrapper.MeshichaNiud();
            meshichaNiud.KOD_SUG_PEULA = '1';
            meshichaNiud.RACHIV_NIMSHACH_NUYAD = '2';
            meshichaNiud.SCHOOM_MESHICHA_NIUD = '35000';
            meshichaNiud.TAARICH_BIZOA = '2025-03-10';
            meshichaNiud.TAARICH_ERECH = '2025-03-15';
            meshichaNiud.KNAS_MESHICHA_NIUD = '500';
            meshichaNiud.KOD_MEZAHE_KOPA_MEKABELET = '1';
            meshichaNiud.SHEM_KOPA_MEKABELET = 'הראל פנסיה';
            meshichaNiud.ILAT_HAAVARA = '1';
            meshichaNiud.MOED_KOVEA = '2025-12-31';

            meshichaNiudList.add(meshichaNiud);
            policy1.meshichaNiud = meshichaNiudList;

            List<MislakaWrapper.ChovPigur> chovPigurList = new List<MislakaWrapper.ChovPigur>();

            MislakaWrapper.ChovPigur chovPigur = new MislakaWrapper.ChovPigur();
            chovPigur.KAYAM_CHOV_O_PIGUR = '1';
            chovPigur.TAARICH_TECHILAT_PIGUR = '2024-12-01';
            chovPigur.TAARICH_TECHILAT_PIGUR_NOCHECHI = '2025-01-01';
            chovPigur.MISPAR_CHODSHEI_PIGUR = '3';
            chovPigur.SUG_HOV = 'הלוואה';
            chovPigur.TOTAL_CHOVOT_O_PIGURIM = '2500';
            chovPigur.KSAFIM_LO_MESHUYACHIM_MAASIK = '1000';

            chovPigurList.add(chovPigur);
            policy1.chovPigur = chovPigurList;

            List<MislakaWrapper.HotzaotBafoalLehodeshDivoach> hotzaotList = new List<MislakaWrapper.HotzaotBafoalLehodeshDivoach>();

            MislakaWrapper.HotzaotBafoalLehodeshDivoach hotzaot = new MislakaWrapper.HotzaotBafoalLehodeshDivoach();
            hotzaot.SHEUR_DMEI_NIHUL_HAFKADA = '0.6';
            hotzaot.TOTAL_DMEI_NIHUL_HAFKADA = '60';
            hotzaot.SHEUR_DMEI_NIHUL_TZVIRA = '0.2';
            hotzaot.TOTAL_DMEI_NIHUL_TZVIRA = '20';
            hotzaot.SACH_DMEI_NIHUL_ACHERIM = '10';
            hotzaot.HOTZOT_NIHUL_ASHKAOT = '1';
            hotzaot.TOTAL_DMEI_NIHUL_POLISA_O_HESHBON = '55';
            hotzaot.DEMI_AAVARAT_MASLOL = '15';
            hotzaot.DMEI_NIUL_MENAEL_TIKIM = '8';
            hotzaot.MEMOTZA_SHEUR_DMEI_NIHUL_HAFKADA = '0.5';
            hotzaot.MEMOTZA_TOTAL_DMEI_NIHUL_HAFKADA = '48';
            hotzaot.OFEN_GEVIAT_DMEI_BITUACH = '1';
            hotzaot.SACH_DMEI_BITUAH_SHENIGBOO = '35';

            hotzaotList.add(hotzaot);
            policy1.HotzaotBafoalLehodeshDivoach = hotzaotList;

            List<MislakaWrapper.PerutYitrotLesofShanaKodemet> yitrotShanaKodemetList = new List<MislakaWrapper.PerutYitrotLesofShanaKodemet>();

            MislakaWrapper.PerutYitrotLesofShanaKodemet yitrotShanaKodemet = new MislakaWrapper.PerutYitrotLesofShanaKodemet();
            yitrotShanaKodemet.YITRAT_SOF_SHANA = '12000';
            yitrotShanaKodemet.ERECH_PIDYON_SOF_SHANA = '10000';
            yitrotShanaKodemet.ERECH_MESOLAK_SOF_SHANA = '9500';
            yitrotShanaKodemet.YISKON_YITRAT_KESAFIM = '1500';

            yitrotShanaKodemetList.add(yitrotShanaKodemet);
            policy1.PerutYitrotLesofShanaKodemet = yitrotShanaKodemetList;

            List<MislakaWrapper.PerutYitrot> perutYitrotList = new List<MislakaWrapper.PerutYitrot>();

            MislakaWrapper.PerutYitrot perutYitrot = new MislakaWrapper.PerutYitrot();
            perutYitrot.KOD_SUG_ITRA = '1';
            perutYitrot.KOD_SUG_HAFRASHA = '2';
            perutYitrot.TOTAL_CHISACHON_MTZBR = '1000';
            perutYitrot.TOTAL_ERKEI_PIDION = '15';
            perutYitrotList.add(perutYitrot);

            policy1.PerutYitrot = perutYitrotList;

            List<MislakaWrapper.PerutYitraLeTkufa> yitraLeTkufaList = new List<MislakaWrapper.PerutYitraLeTkufa>();

            MislakaWrapper.PerutYitraLeTkufa yitraLeTkufa = new MislakaWrapper.PerutYitraLeTkufa();
            yitraLeTkufa.KOD_TECHULAT_SHICHVA = '2025-01';
            yitraLeTkufa.TIKRAT_HAFKADA_MUTEVET = '8000';
            yitraLeTkufa.REKIV_ITRA_LETKUFA = '9500';
            yitraLeTkufa.SUG_ITRA_LETKUFA = 'שנתי';
            yitraLeTkufa.SACH_ITRA_LESHICHVA_BESHACH = '9700';

            yitraLeTkufaList.add(yitraLeTkufa);
            policy1.PerutYitraLeTkufa = yitraLeTkufaList;

            List<MislakaWrapper.PerutMivneDmeiNihul> perutMivneDmeiNihulList = new List<MislakaWrapper.PerutMivneDmeiNihul>();

            MislakaWrapper.PerutMivneDmeiNihul perutMivneDmeiNihul = new MislakaWrapper.PerutMivneDmeiNihul();
            perutMivneDmeiNihul.GOVA_DMEI_NIHUL_NIKBA_AL_PI_HOTZAOT_BAPOAL = '12';
            perutMivneDmeiNihul.SUG_HOTZAA = '1';
            perutMivneDmeiNihul.KOD_MASLUL_DMEI_NIHUL = '1';
            perutMivneDmeiNihul.MEAFYENEI_MASLUL_DMEI_NIHUL = '1';
            perutMivneDmeiNihul.SHEUR_DMEI_NIHUL = '2';
            perutMivneDmeiNihul.TAARICH_IDKUN_SHEUR_DNHL = '2015-05-05';
            perutMivneDmeiNihulList.add(perutMivneDmeiNihul);
            policy1.PerutMivneDmeiNihul = perutMivneDmeiNihulList;

            List<MislakaWrapper.YitrotShonot> yitrotShonotList = new List<MislakaWrapper.YitrotShonot>();

            MislakaWrapper.YitrotShonot yitrotShonot = new MislakaWrapper.YitrotShonot();
            yitrotShonot.TZVIRAT_PITZUIM_PTURIM_MAAVIDIM_KODMIM = '1';
            yitrotShonot.ERECH_PIDION_PITZUIM_LEKITZBA_MAAVIDIM_KODMIM = '1';
            yitrotShonot.TZVIRAT_PITZUIM_MAAVIDIM_KODMIM_BERETZEF_KITZBA = '1';
            yitrotShonot.TZVIRAT_PITZUIM_MAAVIDIM_KODMIM_BERETZEF_ZECHUYOT = '1';
            yitrotShonot.TZVIRAT_PITZUIM_31_12_1999_LEKITZBA = '1';
            yitrotShonotList.add(yitrotShonot);
            policy1.YitrotShonot = yitrotShonotList;

            List<MislakaWrapper.NesilutTag> nesilutTagList = new List<MislakaWrapper.NesilutTag>();

            MislakaWrapper.NesilutTag nesilutTag = new MislakaWrapper.NesilutTag();
            nesilutTag.MOED_NEZILUT_TAGMULIM = '2025-12-31';
            nesilutTag.YITRAT_KASPEY_TAGMULIM = '7200';

            nesilutTagList.add(nesilutTag);
            policy1.NesilutTag = nesilutTagList;

            MislakaWrapper.YitraLefiGilPrisha yitra = new MislakaWrapper.YitraLefiGilPrisha();
            yitra.GIL_PRISHA = '67';
            yitra.TOTAL_CHISACHON_MITZTABER_TZAFUY = '200000';
            yitra.TZVIRAT_CHISACHON_CHAZUYA_LELO_PREMIYOT = '180000';
            yitra.MEKADEM_MOVTACH_LEPRISHA = '1.5';
            yitra.MEKADEM_HAVTACHST_TOCHELET = '1.2';
            yitra.MEKADEM_HAVTACHST_TOCHELETPRISHA = '1.1';
            yitra.SHEM_MASLOL = '1';
            yitra.MEKADEM_HAVTACHAT_TSUA = '2.5';
            yitra.MEKADEM_HAVTACHAT_TSUATKUFA = '2.3';
            yitra.TKUFAT_HAGBALA_BESHANIM = '12';
            yitra.TOCHELET_MASHPIA_KITZBA = '2';
            yitra.TSUA_MASHPIA_KITZBA = '1';
            yitra.SHEUR_PNS_ZIKNA_TZFUYA = '70';

            MislakaWrapper.Kupa kupa = new MislakaWrapper.Kupa();
            kupa.SUG_KUPA = '1';
            kupa.SCHUM_KITZVAT_ZIKNA = '2000';
            kupa.KITZVAT_HODSHIT_TZFUYA = '1800';
            kupa.ACHUZ_TSUA_BATACHAZIT = '5';
            kupa.TOTAL_ITRA_TZFUYA_MECHUSHAV_LEHON_IM_PREMIOT = '100000';
            kupa.TZVIRAT_CHISACHON_TZFUYA_LEHON_LELO_PREMIYOT = '90000';
            kupa.TOTAL_SCHUM_MTZBR_TZAFUY_LEGIL_PRISHA_MECHUSHAV_LEKITZBA_IM_PREMIYOT = '120,000';
            kupa.TOTAL_SCHUM_MITZVTABER_TZFUY_LEGIL_PRISHA_MECHUSHAV_HAMEYOAD_LEKITZBA_LELO_PREMIYOT = '110000';

            yitra.Kupa = new List<MislakaWrapper.Kupa>{ kupa };
            List<MislakaWrapper.YitraLefiGilPrisha> yitraList = new List<MislakaWrapper.YitraLefiGilPrisha>{
                yitra
            };
            policy1.YitraLefiGilPrisha = yitraList;

            List<MislakaWrapper.Kisui> kisuiList = new List<MislakaWrapper.Kisui>();

            MislakaWrapper.Kisui kisui = new MislakaWrapper.Kisui();
            kisui.MISPAR_KISUI_BE_YATZRAN = 'sdsa';
            kisui.SHEM_KISUI_YATZRAN = 'asdsa';
            kisui.SUG_KISUI_ETZEL_YATZRAN = '1';
            kisui.MISPAR_POLISA_O_HESHBON_NEGDI = 'dsadsa';
            kisuiList.add(kisui);
            policy1.Kisuim = kisuiList;

            List<MislakaWrapper.PerutMasluleiHashkaa> PerutMasluleiHashkaaList = new List<MislakaWrapper.PerutMasluleiHashkaa>();

            MislakaWrapper.PerutMasluleiHashkaa perutMasluleiHashkaa = new MislakaWrapper.PerutMasluleiHashkaa();
            perutMasluleiHashkaa.KOD_SUG_MASLUL = '1';
            perutMasluleiHashkaa.KOD_SUG_HAFRASHA = '1';
            PerutMasluleiHashkaaList.add(perutMasluleiHashkaa);

            policy1.PerutMasluleiHashkaa = PerutMasluleiHashkaaList;

            List<MislakaWrapper.NetuneiGvia> NetuneiGviaList = new List<MislakaWrapper.NetuneiGvia>();

            MislakaWrapper.NetuneiGvia collection = new MislakaWrapper.NetuneiGvia();
            collection.SHEM_MESHALEM = 'asdas';
            collection.SUG_TEUDA_MESHALEM = '2';
            collection.MISPAR_ZIHUY_MESHALEM = '23121023';
            collection.KOD_EMTZAEI_TASHLUM = '1';
            collection.TADIRUT_TASHLUM = '2';
            collection.CHODESH_YECHUS = '1';
            collection.ACHUZ_TAT_SHNATIYOT = '1.3';
            collection.OFEN_HATZMADAT_GVIA = '1';
            collection.ACHUZ_TAT_SHNATIYOT = '1';

            NetuneiGviaList.add(collection);
            policy1.NetuneiGvia = NetuneiGviaList;

            List<MislakaWrapper.PerutHafrashotLePolisa> hafrashotList = new List<MislakaWrapper.PerutHafrashotLePolisa>();

            MislakaWrapper.PerutHafrashotLePolisa hafrashot = new MislakaWrapper.PerutHafrashotLePolisa();
            hafrashot.SUG_HAMAFKID = '1';
            hafrashot.SUG_HAFRASHA = '1';
            hafrashot.ACHUZ_HAFRASHA = '1';
            hafrashot.SCHUM_HAFRASHA = '1';
            hafrashot.TAARICH_MADAD = '';

            policy1.PerutHafrashotLePolisa = hafrashotList;

            MislakaWrapper.policy policy2 = new MislakaWrapper.policy();
            policy2.YeshutMaasik = new List<MislakaWrapper.YeshutMaasik>();
            policy2.YeshutMaasik.add(maasik);
            policy2.MISPAR_POLISA_O_HESHBON = '121216';
            policy2.MISPAR_POLISA_NAKI = '121216';
            policy2.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
            policy2.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456788';
            policy2.PerutHafrashotLePolisa = hafrashotList;
            policy2.NesilutTag = nesilutTagList;
            policy2.PerutYitraLeTkufa = yitraLeTkufaList;
            payload.policies.add(policy1);
            payload.policies.add(policy2);
            payload1.policies.add(policy1);
            payload1.policies.add(policy2);

            List<Policy_Staging__c> stageList = new List<Policy_Staging__c>();
            List<Policy_Staging__c> stageList1 = new List<Policy_Staging__c>();
            String payloadId1 = String.valueOf(Crypto.getRandomLong());
            String payloadId2 = String.valueOf(Crypto.getRandomLong());

            for (MislakaWrapper.policy policy : payload1.policies) {
                Policy_Staging__c rec = new Policy_Staging__c();
                rec.Payload_ID__c = payloadId1;
                rec.Status__c = 'Processing';
                rec.Source__c = 'Mislaka';
                rec.Load_Identifier__c = loadId.Id;
                rec.Policy_Json__c = JSON.serialize(policy); // Each entry < 131,072 chars
                stageList.add(rec);
            }

            for (MislakaWrapper.policy policy : payload.policies) {
                Policy_Staging__c rec = new Policy_Staging__c();
                rec.Payload_ID__c = payloadId2;
                rec.Status__c = 'Processing';
                rec.Source__c = 'Mislaka';
                rec.Load_Identifier__c = loadId.Id;
                rec.Policy_Json__c = JSON.serialize(policy); // Each entry < 131,072 chars
                stageList1.add(rec);
            }

            insert stageList1;
            insert stageList;

            // Run batch as test user - staging records with Source__c already created as admin
            System.runAs(user) {
                Test.startTest();

                // Start batch process
                System.Debug(payload);
                System.Debug(payload1);

                MislakaBatchController batch = new MislakaBatchController(
                    payloadId1,
                    loadId.Id,
                    payload.productType,
                    carrier
                );

                MislakaBatchController batch1 = new MislakaBatchController(
                    payloadId2,
                    loadId.Id,
                    payload1.productType,
                    carrier
                );
                Database.executeBatch(batch);
                Database.executeBatch(batch1);
                Test.stopTest();

                // Verify staging records were created with Source
                List<Policy_Staging__c> stagingRecords = [
                    SELECT Id, Source__c, Status__c
                    FROM Policy_Staging__c
                    WHERE Load_Identifier__c = :loadId.Id
                ];
                System.debug('Staging records found: ' + stagingRecords.size());
                for (Policy_Staging__c sr : stagingRecords) {
                    System.debug(
                        'Staging Source: ' +
                            sr.Source__c +
                            ', Status: ' +
                            sr.Status__c
                    );
                }

                // Assertions: Verify records are processed correctly
                List<Life_Policy__c> policies = [
                    SELECT Id, Source__c
                    FROM Life_Policy__c
                    WHERE Batch_External_ID__c = 'POL123'
                ];

                // Verify source was propagated from staging to Life_Policy__c
                List<Life_Policy__c> allPolicies = [
                    SELECT Id, Source__c, Batch_External_ID__c, Policy_Number__c
                    FROM Life_Policy__c
                ];
                System.debug(
                    'Total Life_Policy__c records: ' + allPolicies.size()
                );
                for (Life_Policy__c pol : allPolicies) {
                    System.debug(
                        'Policy: ' +
                            pol.Policy_Number__c +
                            ', Source: ' +
                            pol.Source__c +
                            ', External ID: ' +
                            pol.Batch_External_ID__c
                    );
                }

                System.assertNotEquals(
                    0,
                    allPolicies.size(),
                    'Should have created Life_Policy__c records'
                );
                for (Life_Policy__c pol : allPolicies) {
                    System.assertEquals(
                        'Mislaka',
                        pol.Source__c,
                        'Life_Policy__c.Source__c should be set to Mislaka from staging record'
                    );
                }

                // Verify source was propagated to Policy_Coverage__c
                List<Policy_Coverage__c> coverages = [
                    SELECT Id, Source__c
                    FROM Policy_Coverage__c
                ];
                System.assertNotEquals(
                    0,
                    coverages.size(),
                    'Should have created Policy_Coverage__c records'
                );
                for (Policy_Coverage__c cov : coverages) {
                    System.assertEquals(
                        'Mislaka',
                        cov.Source__c,
                        'Policy_Coverage__c.Source__c should be set to Mislaka from staging record'
                    );
                }

                List<Account> accounts = [
                    SELECT Id
                    FROM Account
                    WHERE Batch_External_ID__c = '123456789'
                ];

                List<Contact> contacts = [
                    SELECT Id
                    FROM Contact
                    WHERE Batch_External_ID__c = '123456789'
                ];
            }
        }
    }

    /**
     * Rule: same policy number + same owner National_ID → UPDATE. Same policy
     * number but different owner → INSERT a new policy under the inbound
     * customer (not fail). Within one batch with two rows sharing a policy
     * number across different customers, the same-owner row updates the
     * existing record, the foreign-owner row creates a new one, and the
     * pre-existing record stays owned by its original Contact.
     */
    @isTest
    static void shouldInsertNewPolicyWhenPolicyExistsForDifferentNationalIdIn2100Batch() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE Name = 'TestLoad'
            LIMIT 1
        ];
        Contact contactA = [
            SELECT Id, National_ID__c
            FROM Contact
            WHERE National_ID__c = '123456789'
            LIMIT 1
        ];

        // Pre-existing Life_Policy for Contact A on policy 'PFS400_X' (collision target).
        Life_Policy__c existingForA = new Life_Policy__c(
            Name = 'Existing-A',
            Policy_Number__c = 'PFS400_X',
            Policy_Number_Normalized__c = 'PFS400_X',
            Insured_Person__c = contactA.Id,
            Source__c = 'Mislaka'
        );
        insert existingForA;

        // Row A: same owner as existing → must UPDATE.
        MislakaWrapper.policy rowA = new MislakaWrapper.policy();
        rowA.MISPAR_POLISA_O_HESHBON = 'PFS400_X';
        rowA.MISPAR_POLISA_NAKI = 'PFS400_X';
        rowA.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        rowA.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456789';

        // Row B: different customer (insured2, National_ID 123456788) but
        // same policy_number → must SKIP (collision).
        MislakaWrapper.policy rowB = new MislakaWrapper.policy();
        rowB.MISPAR_POLISA_O_HESHBON = 'PFS400_X';
        rowB.MISPAR_POLISA_NAKI = 'PFS400_X';
        rowB.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        rowB.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456788';

        String payloadId = String.valueOf(Crypto.getRandomLong());
        Policy_Staging__c stagingA = new Policy_Staging__c(
            Payload_ID__c = payloadId,
            Status__c = 'Processing',
            Source__c = 'Mislaka_2100',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(rowA)
        );
        Policy_Staging__c stagingB = new Policy_Staging__c(
            Payload_ID__c = payloadId,
            Status__c = 'Processing',
            Source__c = 'Mislaka_2100',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(rowB)
        );
        insert new List<Policy_Staging__c>{ stagingA, stagingB };

        System.runAs(user) {
            Test.startTest();
            MislakaBatchController batch = new MislakaBatchController(
                payloadId,
                loadId.Id,
                '2',
                carrier
            );
            Database.executeBatch(batch);
            Test.stopTest();
        }

        // Contact A's pre-existing record must still be A's (not transferred).
        Life_Policy__c reloadA = [
            SELECT Id, Insured_Person__c
            FROM Life_Policy__c
            WHERE Id = :existingForA.Id
        ];
        System.assertEquals(
            contactA.Id,
            reloadA.Insured_Person__c,
            'Contact A pre-existing policy must remain owned by A'
        );

        // Staging B must succeed (foreign owner → INSERT new under that owner).
        Policy_Staging__c reloadStagingB = [
            SELECT Status__c
            FROM Policy_Staging__c
            WHERE Id = :stagingB.Id
        ];
        System.assertNotEquals(
            'Failed',
            reloadStagingB.Status__c,
            'Foreign-owner row must not be marked Failed under the new rule'
        );

        // A brand-new Life_Policy must exist under the foreign owner
        // (National_ID 123456788) for the same policy_number.
        List<Life_Policy__c> newForB = [
            SELECT Id, Insured_Person__r.National_ID__c
            FROM Life_Policy__c
            WHERE
                Policy_Number_Normalized__c = 'PFS400_X'
                AND Id != :existingForA.Id
                AND Insured_Person__r.National_ID__c = '123456788'
        ];
        System.assertEquals(
            1,
            newForB.size(),
            'Foreign-owner row must create a new Life_Policy under the inbound customer'
        );

        // Load record completes cleanly — no failures, just a logged INSERT.
        Load_Identifier__c reloadLog = [
            SELECT Load_Status__c, Event_File_Content__c
            FROM Load_Identifier__c
            WHERE Id = :loadId.Id
        ];
        System.assertEquals(
            'Completed',
            reloadLog.Load_Status__c,
            'No-failure batch must be Completed'
        );
        System.assert(
            reloadLog.Event_File_Content__c != null &&
                reloadLog.Event_File_Content__c.contains('PFS400_X') &&
                reloadLog.Event_File_Content__c.contains('INSERTING new'),
            'Event_File_Content__c must contain the per-batch INSERT log'
        );
    }

    /**
     * Map-collision regression: when two pre-existing Life_Policy records
     * share the same policy number but belong to different owners (A and B),
     * the matcher must find the owner-matching record instead of falling
     * through to INSERT. Catches the prior bug where Map<String,Life_Policy>
     * dropped all-but-one candidate per key.
     */
    @isTest
    static void shouldMatchOwnerAmongMultipleExistingPoliciesWithSameNumber() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Load_Identifier__c loadId = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE Name = 'TestLoad'
            LIMIT 1
        ];
        Contact contactA = [
            SELECT Id, National_ID__c
            FROM Contact
            WHERE National_ID__c = '123456789'
            LIMIT 1
        ];
        Contact contactB = [
            SELECT Id, National_ID__c
            FROM Contact
            WHERE National_ID__c = '123456788'
            LIMIT 1
        ];

        // Two existing policies sharing the same policy number but owned by
        // different Contacts. Without the list-based map, only one survives
        // the dedup map and the other would be wrongly re-INSERTED.
        List<Life_Policy__c> existing = new List<Life_Policy__c>{
            new Life_Policy__c(
                Name = 'Existing-A-MC',
                Policy_Number__c = 'PFS400_MC',
                Policy_Number_Normalized__c = 'PFS400_MC',
                Insured_Person__c = contactA.Id,
                Source__c = 'Mislaka'
            ),
            new Life_Policy__c(
                Name = 'Existing-B-MC',
                Policy_Number__c = 'PFS400_MC',
                Policy_Number_Normalized__c = 'PFS400_MC',
                Insured_Person__c = contactB.Id,
                Source__c = 'Mislaka'
            )
        };
        insert existing;
        Id existingAId = existing[0].Id;
        Id existingBId = existing[1].Id;

        // Inbound payload for Contact A. The matcher must find A's record
        // even when B is the one that survived the legacy map.
        MislakaWrapper.policy rowA = new MislakaWrapper.policy();
        rowA.MISPAR_POLISA_O_HESHBON = 'PFS400_MC';
        rowA.MISPAR_POLISA_NAKI = 'PFS400_MC';
        rowA.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        rowA.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456789';

        String payloadId = String.valueOf(Crypto.getRandomLong());
        Policy_Staging__c stagingA = new Policy_Staging__c(
            Payload_ID__c = payloadId,
            Status__c = 'Processing',
            Source__c = 'Mislaka_2100',
            Load_Identifier__c = loadId.Id,
            Policy_Json__c = JSON.serialize(rowA)
        );
        insert stagingA;

        System.runAs(user) {
            Test.startTest();
            MislakaBatchController batch = new MislakaBatchController(
                payloadId,
                loadId.Id,
                '2',
                carrier
            );
            Database.executeBatch(batch);
            Test.stopTest();
        }

        // Both pre-existing records must still exist with their original
        // owners — neither transferred, neither duplicated.
        Map<Id, Life_Policy__c> reloaded = new Map<Id, Life_Policy__c>(
            [
                SELECT Id, Insured_Person__c
                FROM Life_Policy__c
                WHERE Id IN :new List<Id>{ existingAId, existingBId }
            ]
        );
        System.assertEquals(
            contactA.Id,
            reloaded.get(existingAId).Insured_Person__c,
            'A pre-existing record must remain owned by A'
        );
        System.assertEquals(
            contactB.Id,
            reloaded.get(existingBId).Insured_Person__c,
            'B pre-existing record must remain owned by B'
        );

        // No third Life_Policy was created for A — the matcher correctly
        // updated the existing A record instead of inserting a duplicate.
        Integer countForA = [
            SELECT COUNT()
            FROM Life_Policy__c
            WHERE
                Policy_Number_Normalized__c = 'PFS400_MC'
                AND Insured_Person__c = :contactA.Id
        ];
        System.assertEquals(
            1,
            countForA,
            'Inbound for A must UPDATE existing A record, not INSERT a duplicate'
        );
    }

    /**
     * PFS-400 positive path (Path 3 / 9100-Contact reimport): when a Mislaka
     * re-import targets the SAME pre-existing Contact via Batch_External_ID,
     * the matcher must take the UPDATE branch (no duplicate, no collision).
     */
    @isTest
    static void shouldUseBatchExternalIdMatchPathForMislakaReimport() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Contact insured = [
            SELECT Id, National_ID__c
            FROM Contact
            WHERE National_ID__c = '123456789'
            LIMIT 1
        ];

        // 9100-Contact load: ties the batch to a pre-existing Contact.
        Load_Identifier__c reimportLoad = new Load_Identifier__c(
            Name = 'Reimport9100',
            File_Name__c = 'reimport.csv',
            Insured_Person__c = insured.Id,
            Event_Type__c = '9100'
        );
        insert reimportLoad;

        // Pre-existing Life_Policy with Batch_External_ID, owned by the same
        // Contact → must MATCH via the Batch_External_ID OR clause and UPDATE.
        Life_Policy__c existing = new Life_Policy__c(
            Name = 'Existing-Reimport',
            Policy_Number__c = 'PFS400_REIMPORT',
            Policy_Number_Normalized__c = 'PFS400_REIMPORT',
            Batch_External_ID__c = 'PFS400_REIMPORT_EXT',
            Insured_Person__c = insured.Id,
            Source__c = 'Mislaka'
        );
        insert existing;

        MislakaWrapper.policy policy = new MislakaWrapper.policy();
        policy.MISPAR_POLISA_O_HESHBON = 'PFS400_REIMPORT_EXT';
        policy.MISPAR_POLISA_NAKI = 'PFS400_REIMPORT';
        policy.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456789';

        String payloadId = String.valueOf(Crypto.getRandomLong());
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = payloadId,
            Status__c = 'Processing',
            Source__c = 'Mislaka',
            Load_Identifier__c = reimportLoad.Id,
            Policy_Json__c = JSON.serialize(policy)
        );
        insert staging;

        System.runAs(user) {
            Test.startTest();
            MislakaBatchController batch = new MislakaBatchController(
                payloadId,
                reimportLoad.Id,
                '2',
                carrier
            );
            Database.executeBatch(batch);
            Test.stopTest();
        }

        // Original record must still exist (queried by Id, not by Policy_Number
        // since builder.createPolicy may rewrite Policy_Number__c during update).
        // The key invariant: same owner, no duplicate created.
        List<Life_Policy__c> reloadExisting = [
            SELECT Id, Insured_Person__c
            FROM Life_Policy__c
            WHERE Id = :existing.Id
        ];
        System.assertEquals(
            1,
            reloadExisting.size(),
            'Reimport must not delete the existing record'
        );
        System.assertEquals(
            insured.Id,
            reloadExisting[0].Insured_Person__c,
            'Insured_Person__c must remain owned by the same Contact after reimport update'
        );

        // No duplicate: only one Life_Policy under this Contact for this batch's policy.
        Integer policyCountForInsured = [
            SELECT COUNT()
            FROM Life_Policy__c
            WHERE
                Insured_Person__c = :insured.Id
                AND (Policy_Number_Normalized__c = 'PFS400_REIMPORT'
                OR Policy_Number__c = 'PFS400_REIMPORT'
                OR Batch_External_ID__c = 'PFS400_REIMPORT_EXT')
        ];
        System.assertEquals(
            1,
            policyCountForInsured,
            'Reimport must update, not duplicate'
        );

        Load_Identifier__c reloadLog = [
            SELECT Load_Status__c
            FROM Load_Identifier__c
            WHERE Id = :reimportLoad.Id
        ];
        System.assertEquals(
            'Completed',
            reloadLog.Load_Status__c,
            'Clean reimport must be Completed'
        );
    }

    /**
     * Rule (Path 3 / 9100-Contact): when the pre-existing Contact for the 9100
     * load is Contact B but the existing Life_Policy is owned by Contact A,
     * the row must INSERT a new policy under Contact B — not transfer A's
     * record and not fail. A's record stays owned by A.
     */
    @isTest
    static void shouldInsertNewPolicyForBWhenExistingPolicyOwnedByAIn9100Path() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.isEmpty()) {
            return;
        }
        User user = users[0];

        Account carrier = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Carrier'
            LIMIT 1
        ];
        Contact contactA = [
            SELECT Id
            FROM Contact
            WHERE National_ID__c = '123456789'
            LIMIT 1
        ];
        Contact contactB = [
            SELECT Id
            FROM Contact
            WHERE National_ID__c = '123456788'
            LIMIT 1
        ];

        // 9100 load tied to Contact B, but the pre-existing policy belongs to A.
        Load_Identifier__c bLoad = new Load_Identifier__c(
            Name = '9100ForB',
            File_Name__c = '9100b.csv',
            Insured_Person__c = contactB.Id,
            Event_Type__c = '9100'
        );
        insert bLoad;

        Life_Policy__c existingForA = new Life_Policy__c(
            Name = 'Existing-A-9100',
            Policy_Number__c = 'PFS400_Y',
            Policy_Number_Normalized__c = 'PFS400_Y',
            Insured_Person__c = contactA.Id,
            Source__c = 'Mislaka'
        );
        insert existingForA;

        MislakaWrapper.policy policy = new MislakaWrapper.policy();
        policy.MISPAR_POLISA_O_HESHBON = 'PFS400_Y';
        policy.MISPAR_POLISA_NAKI = 'PFS400_Y';
        policy.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
        policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456788';

        String payloadId = String.valueOf(Crypto.getRandomLong());
        Policy_Staging__c staging = new Policy_Staging__c(
            Payload_ID__c = payloadId,
            Status__c = 'Processing',
            Source__c = 'Mislaka',
            Load_Identifier__c = bLoad.Id,
            Policy_Json__c = JSON.serialize(policy)
        );
        insert staging;

        System.runAs(user) {
            Test.startTest();
            MislakaBatchController batch = new MislakaBatchController(
                payloadId,
                bLoad.Id,
                '2',
                carrier
            );
            Database.executeBatch(batch);
            Test.stopTest();
        }

        // A's record must remain owned by A (no transfer to B).
        Life_Policy__c reloadA = [
            SELECT Id, Insured_Person__c
            FROM Life_Policy__c
            WHERE Id = :existingForA.Id
        ];
        System.assertEquals(
            contactA.Id,
            reloadA.Insured_Person__c,
            'Contact A pre-existing policy must remain owned by A'
        );

        // B must now own a NEW Life_Policy for that policy_number.
        List<Life_Policy__c> bPolicies = [
            SELECT Id
            FROM Life_Policy__c
            WHERE
                Policy_Number_Normalized__c = 'PFS400_Y'
                AND Insured_Person__c = :contactB.Id
        ];
        System.assertEquals(
            1,
            bPolicies.size(),
            'Contact B must get a new Life_Policy under the new rule'
        );

        Policy_Staging__c reloadStaging = [
            SELECT Status__c
            FROM Policy_Staging__c
            WHERE Id = :staging.Id
        ];
        System.assertNotEquals(
            'Failed',
            reloadStaging.Status__c,
            '9100 cross-Contact row must succeed (insert) under the new rule'
        );

        Load_Identifier__c reloadLog = [
            SELECT Load_Status__c, Event_File_Content__c
            FROM Load_Identifier__c
            WHERE Id = :bLoad.Id
        ];
        System.assertEquals(
            'Completed',
            reloadLog.Load_Status__c,
            'No-failure batch must be Completed'
        );
        System.assert(
            reloadLog.Event_File_Content__c != null &&
            reloadLog.Event_File_Content__c.contains('PFS400_Y') &&
            reloadLog.Event_File_Content__c.contains('INSERTING new'),
            'Event_File_Content__c must contain the INSERT log entry'
        );
    }

    @isTest
    static void testBatchJobExecution_Mislaka2100() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];

            // Retrieve test data BEFORE System.runAs to ensure admin permissions
            Account carrier = [
                SELECT Id
                FROM Account
                WHERE Name = 'Test Carrier'
                LIMIT 1
            ];
            Load_Identifier__c loadId = [
                SELECT Id
                FROM Load_Identifier__c
                WHERE Name = 'TestLoad'
                LIMIT 1
            ];

            // Create minimal test policy for Mislaka_2100
            MislakaWrapper.policy policy = new MislakaWrapper.policy();
            policy.MISPAR_POLISA_O_HESHBON = 'POL2100';
            policy.MISPAR_POLISA_NAKI = 'POL2100_CLEAN';
            policy.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
            policy.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '987654321';

            // Add coverage to test Policy_Coverage__c source propagation
            List<MislakaWrapper.Kisui> kisuiList = new List<MislakaWrapper.Kisui>();
            MislakaWrapper.Kisui kisui = new MislakaWrapper.Kisui();
            kisui.MISPAR_KISUI_BE_YATZRAN = 'COV2100';
            kisui.SHEM_KISUI_YATZRAN = 'Test Coverage 2100';
            kisui.SUG_KISUI_ETZEL_YATZRAN = '1';
            kisuiList.add(kisui);
            policy.Kisuim = kisuiList;

            // Create staging record with Mislaka_2100 source - as admin user
            String payloadId = String.valueOf(Crypto.getRandomLong());
            Policy_Staging__c staging = new Policy_Staging__c();
            staging.Payload_ID__c = payloadId;
            staging.Status__c = 'Processing';
            staging.Source__c = 'Mislaka_2100';
            staging.Load_Identifier__c = loadId.Id;
            staging.Policy_Json__c = JSON.serialize(policy);
            insert staging;

            // Run batch as test user - staging records with Source__c already created as admin
            System.runAs(user) {
                Test.startTest();

                // Execute batch
                MislakaBatchController batch = new MislakaBatchController(
                    payloadId,
                    loadId.Id,
                    '2',
                    carrier
                );
                Database.executeBatch(batch);
                Test.stopTest();

                // Debug: Check staging records
                List<Policy_Staging__c> stagingRecords = [
                    SELECT Id, Source__c, Status__c, Policy_Number__c
                    FROM Policy_Staging__c
                    WHERE
                        Load_Identifier__c = :loadId.Id
                        AND Payload_ID__c = :payloadId
                ];
                System.debug(
                    'Mislaka_2100 Staging records: ' + stagingRecords.size()
                );
                for (Policy_Staging__c sr : stagingRecords) {
                    System.debug(
                        'Staging - Policy: ' +
                            sr.Policy_Number__c +
                            ', Source: ' +
                            sr.Source__c +
                            ', Status: ' +
                            sr.Status__c
                    );
                }

                // Verify source was propagated from staging to Life_Policy__c
                List<Life_Policy__c> policies = [
                    SELECT Id, Source__c, Policy_Number__c, Batch_External_ID__c
                    FROM Life_Policy__c
                    WHERE Policy_Number__c = 'POL2100'
                ];
                System.debug(
                    'Life_Policy__c records with POL2100: ' + policies.size()
                );

                // Also check all policies
                List<Life_Policy__c> allPolicies = [
                    SELECT Id, Source__c, Policy_Number__c, Batch_External_ID__c
                    FROM Life_Policy__c
                ];
                System.debug(
                    'All Life_Policy__c records: ' + allPolicies.size()
                );
                for (Life_Policy__c pol : allPolicies) {
                    System.debug(
                        'Policy: ' +
                            pol.Policy_Number__c +
                            ', Source: ' +
                            pol.Source__c +
                            ', External ID: ' +
                            pol.Batch_External_ID__c
                    );
                }

                System.assertNotEquals(
                    0,
                    policies.size(),
                    'Should have created Life_Policy__c record for Mislaka_2100'
                );
                for (Life_Policy__c pol : policies) {
                    System.assertEquals(
                        'Mislaka_2100',
                        pol.Source__c,
                        'Life_Policy__c.Source__c should be set to Mislaka_2100 from staging record'
                    );
                }

                // Verify source was propagated to Policy_Coverage__c
                List<Policy_Coverage__c> coverages = [
                    SELECT Id, Source__c, Code_Coverage_Appendix__c
                    FROM Policy_Coverage__c
                    WHERE Code_Coverage_Appendix__c = 'COV2100'
                ];
                System.assertNotEquals(
                    0,
                    coverages.size(),
                    'Should have created Policy_Coverage__c record for Mislaka_2100'
                );
                for (Policy_Coverage__c cov : coverages) {
                    System.assertEquals(
                        'Mislaka_2100',
                        cov.Source__c,
                        'Policy_Coverage__c.Source__c should be set to Mislaka_2100 from staging record'
                    );
                }
            }
        }
    }

    /**
     * Direct predicate test for the blank/all-zeros id guard. The Mislaka
     * ingestion path binds these id sets into `WHERE National_ID__c IN :ids OR
     * Batch_External_ID__c IN :ids`; a blank/zero sentinel there matches ~the
     * whole table on a large org and throws "Too many query rows: 50001". This
     * test locks the contract so the guard can't be silently relaxed.
     */
    @isTest
    static void testIsUsableId_predicate() {
        System.assert(
            MislakaBatchController.isUsableId('123456789'),
            'plain id must be usable'
        );
        System.assert(
            MislakaBatchController.isUsableId('012345678'),
            'leading-zero id must be usable'
        );
        System.assert(
            !MislakaBatchController.isUsableId(null),
            'null must NOT be usable'
        );
        System.assert(
            !MislakaBatchController.isUsableId(''),
            'empty must NOT be usable'
        );
        System.assert(
            !MislakaBatchController.isUsableId('   '),
            'whitespace must NOT be usable'
        );
        System.assert(
            !MislakaBatchController.isUsableId('0'),
            '"0" must NOT be usable'
        );
        System.assert(
            !MislakaBatchController.isUsableId('000000000'),
            'all-zeros must NOT be usable'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Per-policy carrier resolution (VAT-based direct lookup)
    // ─────────────────────────────────────────────────────────────────────────

    @isTest
    static void testResolveCarrierByVat_returnsNullWhenVatBlank() {
        Account analystAccount = new Account(Name = 'אנליסט', Vat_Number__c = '511880460');
        Map<String, Account> byVat = new Map<String, Account>{ '511880460' => analystAccount };

        Account result = MislakaBatchController.resolveCarrierByVat('', byVat);
        System.assertEquals(null, result, 'Blank VAT must return null — no default fallback');
    }

    @isTest
    static void testResolveCarrierByVat_returnsNullWhenMapEmpty() {
        Account result = MislakaBatchController.resolveCarrierByVat(
            '511880460',
            new Map<String, Account>()
        );
        System.assertEquals(null, result, 'Empty carrier map must return null');
    }

    @isTest
    static void testResolveCarrierByVat_returnsNullWhenVatNotFound() {
        Account analystAccount = new Account(Name = 'אנליסט', Vat_Number__c = '511880460');
        Map<String, Account> byVat = new Map<String, Account>{ '511880460' => analystAccount };

        Account result = MislakaBatchController.resolveCarrierByVat('999999999', byVat);
        System.assertEquals(null, result, 'Unknown VAT must return null — no default fallback');
    }

    @isTest
    static void testResolveCarrierByVat_resolvesKnownVat() {
        Account analystAccount = new Account(Name = 'אנליסט', Vat_Number__c = '511880460');
        Account makefetAccount = new Account(Name = 'מגדל מקפת', Vat_Number__c = '512237744');
        Map<String, Account> byVat = new Map<String, Account>{
            '511880460' => analystAccount,
            '512237744' => makefetAccount
        };

        System.assertEquals(analystAccount, MislakaBatchController.resolveCarrierByVat('511880460', byVat), 'Must return analyst by VAT');
        System.assertEquals(makefetAccount, MislakaBatchController.resolveCarrierByVat('512237744', byVat), 'Must return makefet by VAT');
    }

    @isTest
    static void testLoadVatToNameMap_returnsSafelyWhenResourceMissing() {
        // No static resource deployed in test context — must return empty map, not throw.
        Map<String, String> result = MislakaBatchController.loadVatToNameMap();
        System.assertNotEquals(null, result, 'Must never return null');
    }
}