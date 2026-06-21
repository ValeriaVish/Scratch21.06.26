@isTest
private class MislakaBatchProcessorTest {
    @testSetup
    static void setupTestData() {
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
                // Create a test Account (Carrier)
                Account carrier = new Account(Name = 'Test Carrier');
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
                    Policy_Number__c = '321315'
                );
                insert life;
            }
        }
    }

    @isTest
    static void testBatchJobExecution() {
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
                Test.startTest();

                // Retrieve test data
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
                policy2.MISPAR_POLISA_O_HESHBON = '121215';
                policy2.YeshutLakoach = new MislakaWrapper.YeshutLakoach();
                policy2.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456788';
                policy2.PerutHafrashotLePolisa = hafrashotList;
                policy2.NesilutTag = nesilutTagList;
                policy2.PerutYitraLeTkufa = yitraLeTkufaList;
                payload.policies.add(policy1);
                payload.policies.add(policy2);
                payload1.policies.add(policy1);
                payload1.policies.add(policy2);

                // Start batch process
                System.Debug(payload);
                MislakaBatchProcessor batch = new MislakaBatchProcessor(
                    payload,
                    carrier
                );
                MislakaBatchProcessor batch1 = new MislakaBatchProcessor(
                    payload1,
                    carrier
                );
                Database.executeBatch(batch);
                Database.executeBatch(batch1);
                Test.stopTest();
            }
        }
    }
}