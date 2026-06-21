public class MislakaWrapper {
    public String loadId;
    public String mislakaNumber;
    public String productType;
    public String carrierVatId;
    public List<Policy> policies;

    public class Policy {
        public String productType;
        public String ASMACHTA_MEKORIT;
        public String MISPAR_POLISA_O_HESHBON;
        public String MISPAR_POLISA_NAKI;
        public String SHEM_TOCHNIT;
        public String CARRIER_VAT_ID;
        public String KIDOD_ACHID;
        public String MPR_MEFITZ_BE_YATZRAN;
        public String TAARICH_NECHONUT;
        public String TAARICH_HITZTARFUT_MUTZAR;
        public String TAARICH_HITZTARFUT_RISHON;
        public String SUG_KEREN_PENSIA;
        public String PENSIA_VATIKA_O_HADASHA;
        public String TAARICH_IDKUN_STATUS;
        public String STATUS_POLISA_O_CHESHBON;
        public String MEVUTACH;
        public String TAARICH_TCHILA_RISK_ZMANI;
        public String TOM_TOKEF_RISK_ZMANI;
        public String SUG_POLISA;
        public String SUG_TOCHNIT_O_CHESHBON;
        public String MADAD_BASIS;
        public String AZMADA_LEALVAHA;
        public String TAARICH_ACHRON_MOTAV_MUVET;
        public String KOLEL_ZAKAUT_AGACH;
        public String SHIOR_AGACH_MEUADOT;
        public String AVTACHT_TESOA;
        public String TAARICH_CIUM_AVTACHT_TESOA;
        public String MISPAR_GIMLAOT;
        public String TIKUN_190;
        public String KAYAM_KISUY_HIZONI;
        public String KISUY_ISHY_KVOZATI;
        public String MASLUL_BITUACH_BAKEREN_PENSIA;
        public String SHEM_MASLUL_HABITUAH;
        public String HUTAL_SHIABUD;
        public String HUTAL_IKUL;
        public YeshutLakoach YeshutLakoach;
        public List<YeshutMaasik> YeshutMaasik;
        public Tsua Tsua;
        public List<Sheer> Sheer;
        public List<Halvaa> Halvaa;
        public List<PirteyTvia> PirteyTvia;
        public List<PerutMitryot> PerutMitryot;
        public List<NetuneiGvia> NetuneiGvia;
        public List<PirteiHaasaka> PirteiHaasaka;
        public List<YitraLefiGilPrisha> YitraLefiGilPrisha;
        public List<PerutHafrashotLePolisa> PerutHafrashotLePolisa;
        public List<PerutMasluleiHashkaa> PerutMasluleiHashkaa;
        public list<PerutPirteiHafkadaAchrona> PerutPirteiHafkadaAchrona;
        public List<PerutHafkadotMetchilatShana> PerutHafkadotMetchilatShana;
        public List<HafkadotShnatiyot> HafkadotShnatiyot;
        public List<MeshichaNiud> MeshichaNiud;
        public List<ChovPigur> ChovPigur;
        public List<HotzaotBafoalLehodeshDivoach> HotzaotBafoalLehodeshDivoach;
        public List<PerutYitrotLesofShanaKodemet> PerutYitrotLesofShanaKodemet;
        public List<PerutYitrot> PerutYitrot;
        public List<PerutMeyupeKoach> PerutMeyupeKoach;
        public List<PerutMivneDmeiNihul> PerutMivneDmeiNihul;
        public List<PerutYitraLeTkufa> PerutYitraLeTkufa;
        public List<NesilutTag> NesilutTag;
        public List<YitrotShonot> YitrotShonot;
        public List<Kisui> Kisuim;

        // Canonicalize every person national-ID in this policy to the 9-digit
        // zero-padded Israeli form BEFORE any Contact is built. Carrier files
        // frequently drop the leading zero (exported as an 8-digit integer),
        // which then fails the Contact `National_ID_Must_Be_9_Digits` validation
        // rule — the Contact is never created and every child record that
        // references it by Batch_External_ID__c fails with "Foreign key external
        // ID ... not found". Padding here fixes it at a single chokepoint so the
        // collection sets, the created Contacts, and the __r references all use
        // the same canonical value. Employer (Account) ids are intentionally
        // left untouched — they are company numbers in a different namespace and
        // the validation rule applies to Contact only.
        public void normalizeIds() {
            if (YeshutLakoach != null) {
                YeshutLakoach.MISPAR_ZIHUY_LAKOACH = MislakaWrapper.normalizeNationalId(
                    YeshutLakoach.MISPAR_ZIHUY_LAKOACH
                );
            }
            if (Sheer != null) {
                for (Sheer s : Sheer) {
                    if (s != null) {
                        s.MISPAR_ZIHUY_SHEERIM = MislakaWrapper.normalizeNationalId(
                            s.MISPAR_ZIHUY_SHEERIM
                        );
                    }
                }
            }
            if (PerutMeyupeKoach != null) {
                for (PerutMeyupeKoach mk : PerutMeyupeKoach) {
                    if (mk != null) {
                        mk.MISPAR_ZIHUY = MislakaWrapper.normalizeNationalId(
                            mk.MISPAR_ZIHUY
                        );
                    }
                }
            }
            if (Kisuim != null) {
                for (Kisui k : Kisuim) {
                    if (k == null) {
                        continue;
                    }
                    if (k.PirteiMevutach != null) {
                        for (PirteiMevutach pm : k.PirteiMevutach) {
                            if (pm != null) {
                                pm.MISPAR_ZIHUY_LAKOACH = MislakaWrapper.normalizeNationalId(
                                    pm.MISPAR_ZIHUY_LAKOACH
                                );
                            }
                        }
                    }
                    if (k.Mutav != null) {
                        for (Mutav mt : k.Mutav) {
                            if (mt != null) {
                                mt.MISPAR_ZIHUY_MUTAV = MislakaWrapper.normalizeNationalId(
                                    mt.MISPAR_ZIHUY_MUTAV
                                );
                            }
                        }
                    }
                }
            }
        }
    }

    // Zero-pad a numeric Israeli national-ID shorter than 9 digits to exactly 9
    // digits. Non-numeric ids (passports, foreign ids) and ids already >= 9
    // digits are returned untouched so we never corrupt a valid value.
    public static String normalizeNationalId(String id) {
        if (String.isBlank(id)) {
            return id;
        }
        String trimmed = id.trim();
        if (trimmed.isNumeric() && trimmed.length() < 9) {
            while (trimmed.length() < 9) {
                trimmed = '0' + trimmed;
            }
        }
        return trimmed;
    }

    public class YeshutLakoach {
        public String SUG_MEZAHE_LAKOACH;
        public String MISPAR_ZIHUY_LAKOACH;
        public String SHEM_PRATI;
        public String SHEM_MISHPACHA_KODEM;
        public String SHEM_MISHPACHA;
        public String MIN;
        public String TAARICH_LEYDA;
        public String PTIRA;
        public String TAARICH_PTIRA;
        public String MATZAV_MISHPACHTI;
        public String ERETZ;
        public String SHEM_YISHUV;
        public String SEMEL_YESHUV;
        public String SHEM_RECHOV;
        public String MISPAR_BAIT;
        public String MISPAR_KNISA;
        public String MISPAR_DIRA;
        public String MIKUD;
        public String TA_DOAR;
        public String MISPAR_TELEPHONE_KAVI;
        public String MISPAR_SHLUCHA;
        public String MISPAR_CELLULARI;
        public String MISPAR_FAX;
        public String E_MAIL;
        public String HEAROT;
        public String MISPAR_YELADIM;
    }

    public class YeshutMaasik {
        public String MPR_MAASIK_BE_YATZRAN;
        public String SUG_MEZAHE_MAASIK;
        public String MISPAR_MEZAHE_MAASIK;
        public String MISPAR_TIK_NIKUIIM;
        public String SHEM_MAASIK;
        public String ERETZ;
        public String SHEM_YISHUV;
        public String SEMEL_YESHUV;
        public String SHEM_RECHOV;
        public String MISPAR_BAIT;
        public String MISPAR_KNISA;
        public String MISPAR_DIRA;
        public String MIKUD;
        public String TA_DOAR;
        public String MISPAR_TELEPHONE_KAVI;
        public String MISPAR_SHLUCHA;
        public String MISPAR_CELLULARI;
        public String MISPAR_FAX;
        public String E_MAIL;
        public String HEAROT;
    }

    public class Tsua {
        public String SHEUR_TSUA_NETO;
        public String SHEUR_TSUA_BRUTO_CHS_1;
        public String SHEUR_TSUA_MOVTACHAT_MEYOADOT;
        public String REVACH_HEFSED_BENIKOI_HOZAHOT;
        public String SIMAN_REVACH_HEFSED;
        public String ACHUZ_TSUA_BRUTO_CHS_2;
    }

    public class Sheer {
        public String SUG_ZIKA;
        public String KOD_ZIHUI_SHEERIM;
        public String MISPAR_ZIHUY_SHEERIM;
        public String SHEM_PRATI_SHEERIM;
        public String SHEM_MISHPACHA_SHEERIM;
        public String SHEM_MISHPAHA_KODEM;
        public String MIN;
        public String TAARICH_LEIDA;
    }

    public class Halvaa {
        public String YESH_HALVAA_BAMUTZAR;
        public String RAMAT_HALVAA;
        public String MISDAR_SIDURI_SHEL_HAHALVAA;
        public String SCHUM_HALVAA;
        public String TAARICH_KABALAT_HALVAA;
        public String TAARICH_SIYUM_HALVAA;
        public String YITRAT_HALVAA;
        public String TKUFAT_HALVAA;
        public String RIBIT;
        public String SUG_RIBIT;
        public String SUG_HATZNMADA;
        public String TADIRUT_HECHZER_HALVAA;
        public String SUG_HECHZER;
        public String SCHUM_HECHZER_TKUFATI;
    }

    public class PirteyTvia {
        public String YESH_TVIA;
        public String MISPAR_TVIA_BE_YATZRAN;
        public String MISPAR_KISUI_BE_YATZRAN;
        public String SHEM_KISUI_BE_YATZRAN;
        public String SUG_HATVIAA;
        public String OFEN_TASHLUM;
        public String KOD_STATUS_TVIAA;
        public String TAARICH_STATUS_TVIA;
        public String TAARICH_TECHILAT_TASHLUM;
        public String ACHUZ_MEUSHAR_O_K_A_SHICHRUR;
        public String SCHUM_TVIA_MEUSHAR;
        public String ACHUZ_NECHUT;
    }

    public class PerutMitryot {
        public string KAYAM_KISUY_BITUCHI_COLECTIVI_LEAMITIM;
        public string SHEM_MEVATACHAT;
        public string TAARICH_TCHILAT_HABITUACH;
        public string TAARICH_TOM_TKUFAT_HABITUAH;
        public string KOD_SUG_MUTZAR_BITUACH;
        public string SCHUM_BITUACH;
        public string ALUT_KISUI;
        public string MESHALEM_DMEI_HABITUAH;
        public string HAIM_NECHTAM_TOFES_HITZTARFUT;
        public string TADIRUT_HATSHLUM;
    }

    public class NetuneiGvia {
        public String SHEM_MESHALEM;
        public String SUG_TEUDA_MESHALEM;
        public String MISPAR_ZIHUY_MESHALEM;
        public String KOD_EMTZAEI_TASHLUM;
        public String TADIRUT_TASHLUM;
        public String CHODESH_YECHUS;
        public String YOM_GVIYA_BECHODESH;
        public String OFEN_HATZMADAT_GVIA;
        public String ACHUZ_TAT_SHNATIYOT;
    }

    public class YitraLefiGilPrisha {
        public String GIL_PRISHA;
        public String TOTAL_CHISACHON_MITZTABER_TZAFUY;
        public String TZVIRAT_CHISACHON_CHAZUYA_LELO_PREMIYOT;
        public String MEKADEM_MOVTACH_LEPRISHA;
        public String MEKADEM_HAVTACHST_TOCHELET;
        public String MEKADEM_HAVTACHST_TOCHELETPRISHA;
        public String SHEM_MASLOL;
        public String MEKADEM_HAVTACHAT_TSUA;
        public String MEKADEM_HAVTACHAT_TSUATKUFA;
        public String TKUFAT_HAGBALA_BESHANIM;
        public String TOCHELET_MASHPIA_KITZBA;
        public String TSUA_MASHPIA_KITZBA;
        public String SHEUR_PNS_ZIKNA_TZFUYA;
        public List<Kupa> Kupa;
    }

    public class Kupa {
        public String SUG_KUPA;
        public String SCHUM_KITZVAT_ZIKNA;
        public String KITZVAT_HODSHIT_TZFUYA;
        public String ACHUZ_TSUA_BATACHAZIT;
        public String TOTAL_ITRA_TZFUYA_MECHUSHAV_LEHON_IM_PREMIOT;
        public String TZVIRAT_CHISACHON_TZFUYA_LEHON_LELO_PREMIYOT;
        public String TOTAL_SCHUM_MTZBR_TZAFUY_LEGIL_PRISHA_MECHUSHAV_LEKITZBA_IM_PREMIYOT;
        public String TOTAL_SCHUM_MITZVTABER_TZFUY_LEGIL_PRISHA_MECHUSHAV_HAMEYOAD_LEKITZBA_LELO_PREMIYOT;
    }

    public class PerutHafrashotLePolisa {
        public String SUG_HAMAFKID;
        public String SUG_HAFRASHA;
        public String ACHUZ_HAFRASHA;
        public String SCHUM_HAFRASHA;
        public String TAARICH_MADAD;
    }

    public class PerutMasluleiHashkaa {
        public String KOD_SUG_MASLUL;
        public String KOD_SUG_HAFRASHA;
        public String ACHUZ_HAFKADA_LEHASHKAA;
        public String SCHUM_TZVIRA_BAMASLUL;
        public String SHEM_MASLUL_HASHKAA;
        public String SHEUR_DMEI_NIHUL_HAFKADA;
        public String SHEUR_DMEI_NIHUL_HISACHON;
        public String SHEUR_DMEI_NIHUL_HAFKADA_MIVNE;
        public String SHEUR_DMEI_NIHUL_HISACHON_MIVNE;
        public String DMEI_NIHUL_ACHERIM;
        public String TSUA_NETO;
        public String KOD_MASLUL_HASHKAA;
        public String SHIUR_ALUT_SHNATIT_ZPUIA_LMSLUL_HASHKAH;
    }

    public class PerutPirteiHafkadaAchrona {
        public String TAARICH_HAFKADA_ACHARON;
        public String TOTAL_HAFKADA;
        public String HAFKADA_LEHISCHON_A;
        public String HAFKADA_LEHISCHON_B;
        public String TAARICH_ERECH_HAFKADA;
        public String SUG_HAFKADA;
        public String TOTAL_HAFKADA_ACHRONA;
        public list<PerutHafkadaAchrona> PerutHafkadaAchrona;
    }

    public class PerutHafkadaAchrona {
        public String KOD_SUG_HAFKADA;
        public String SUG_HAFRASHA;
        public String SUG_MAFKID;
        public String SACHAR_BERAMAT_HAFKADA;
        public String SCHUM_HAFKADA_SHESHULAM;
        public String CHODESH_SACHAR;
    }

    public class PerutHafkadotMetchilatShana {
        public String TAARICH_ERECH_HAFKADA;
        public String KOD_SUG_HAFKADA;
        public String SUG_HAFRASHA;
        public String SUG_MAFKID;
        public String SCHUM_HAFKADA_SHESHULAM;
        public String SACHAR_BERAMAT_HAFKADA;
        public String CHODESH_SACHAR;
        public String ZMAN_PERAON;
        public String KOD_MEZAHE_KOPA_MAAVIRA;
        public String SHEM_KOPA_MAAVIRA;
        public String MOED_KOVEA_NIUD;
    }

    public class HafkadotShnatiyot {
        public String TOTAL_HAFKADOT_OVED_TAGMULIM_SHANA_NOCHECHIT;
        public String TOTAL_HAFKADOT_MAAVID_TAGMULIM_SHANA_NOCHECHIT;
        public String TOTAL_HAFKADOT_PITZUIM_SHANA_NOCHECHIT;
    }

    public class MeshichaNiud {
        public String KOD_SUG_PEULA;
        public String RACHIV_NIMSHACH_NUYAD;
        public String SCHOOM_MESHICHA_NIUD;
        public String TAARICH_BIZOA;
        public String TAARICH_ERECH;
        public String KNAS_MESHICHA_NIUD;
        public String KOD_MEZAHE_KOPA_MEKABELET;
        public String SHEM_KOPA_MEKABELET;
        public String ILAT_HAAVARA;
        public String MOED_KOVEA;
    }

    public class ChovPigur {
        public String KAYAM_CHOV_O_PIGUR;
        public String TAARICH_TECHILAT_PIGUR;
        public String TAARICH_TECHILAT_PIGUR_NOCHECHI;
        public String MISPAR_CHODSHEI_PIGUR;
        public String SUG_HOV;
        public String TOTAL_CHOVOT_O_PIGURIM;
        public String KSAFIM_LO_MESHUYACHIM_MAASIK;
    }

    public class HotzaotBafoalLehodeshDivoach {
        public String SHEUR_DMEI_NIHUL_HAFKADA;
        public String TOTAL_DMEI_NIHUL_HAFKADA;
        public String SHEUR_DMEI_NIHUL_TZVIRA;
        public String TOTAL_DMEI_NIHUL_TZVIRA;
        public String SACH_DMEI_NIHUL_ACHERIM;
        public String HOTZOT_NIHUL_ASHKAOT;
        public String TOTAL_DMEI_NIHUL_POLISA_O_HESHBON;
        public String DEMI_AAVARAT_MASLOL;
        public String DMEI_NIUL_MENAEL_TIKIM;
        public String MEMOTZA_SHEUR_DMEI_NIHUL_HAFKADA;
        public String MEMOTZA_TOTAL_DMEI_NIHUL_HAFKADA;
        public String OFEN_GEVIAT_DMEI_BITUACH;
        public String SACH_DMEI_BITUAH_SHENIGBOO;
    }

    public class PerutYitrotLesofShanaKodemet {
        public String YITRAT_SOF_SHANA;
        public String ERECH_PIDYON_SOF_SHANA;
        public String ERECH_MESOLAK_SOF_SHANA;
        public String YISKON_YITRAT_KESAFIM;
    }

    public class PerutYitrot {
        public String KOD_SUG_ITRA;
        public String KOD_SUG_HAFRASHA;
        public String TOTAL_CHISACHON_MTZBR;
        public String TOTAL_ERKEI_PIDION;
    }

    public class PerutMeyupeKoach {
        public String KAYAM_MEYUPE_KOACH;
        public String SUG_ZIHUY;
        public String MEYOPE_ZIHUY;
        public String HARSHAA_LEBITZUAE_PEULA;
        public String MISPAR_ZIHUY;
        public String TAARICH_MINUY_SOCHEN;
        public String SHEM_MEYUPE_KOACH;
        public String TAARICH_TOM_TOKEF_YEPUI_KOACH;
    }

    public class PerutMivneDmeiNihul {
        public String GOVA_DMEI_NIHUL_NIKBA_AL_PI_HOTZAOT_BAPOAL;
        public String SUG_HOTZAA;
        public String KOD_MASLUL_DMEI_NIHUL;
        public String MEAFYENEI_MASLUL_DMEI_NIHUL;
        public String SHEUR_DMEI_NIHUL;
        public String TAARICH_IDKUN_SHEUR_DNHL;
        public String DMEI_NIHUL_ACHIDIM;
        public String KOD_MASLUL_HASHKAA_BAAL_DMEI_NIHUL_YECHUDIIM;
        public String OFEN_HAFRASHA;
        public String SCHUM_MAX_DNHL_HAFKADA;
        public String SACH_DMEI_NIHUL_MASLUL;
        public String DMEI_NIHUL_ACHERIM;
        public String KENAS_MESHICHAT_KESAFIM;
        public String KAYEMET_HATAVA;
        public String SUG_HATAVA;
        public String ACHOZ_HATAVA;
        public String TAARICH_SIUM_HATAVA;
    }

    public class PerutYitraLeTkufa {
        public String KOD_TECHULAT_SHICHVA;
        public String TIKRAT_HAFKADA_MUTEVET;
        public String REKIV_ITRA_LETKUFA;
        public String SUG_ITRA_LETKUFA;
        public String SACH_ITRA_LESHICHVA_BESHACH;
    }

    public class NesilutTag {
        public String MOED_NEZILUT_TAGMULIM;
        public String YITRAT_KASPEY_TAGMULIM;
    }

    public class YitrotShonot {
        public String TZVIRAT_PITZUIM_PTURIM_MAAVIDIM_KODMIM;
        public String ERECH_PIDION_PITZUIM_LEKITZBA_MAAVIDIM_KODMIM;
        public String TZVIRAT_PITZUIM_MAAVIDIM_KODMIM_BERETZEF_KITZBA;
        public String TZVIRAT_PITZUIM_MAAVIDIM_KODMIM_BERETZEF_ZECHUYOT;
        public String TZVIRAT_PITZUIM_31_12_1999_LEKITZBA;
        public String ERECH_PIDION_PITZUIM_MAASIK_NOCHECHI;
        public String ERECH_PIDION_MARKIV_PITZUIM_LEMAS_NOCHECHI;
        public String ERECH_PIDION_PITZUIM_MAAVIDIM_KODMIM_RETZEF_ZEHUYUT;
        public String ERECH_PIDION_PITZUIM_LEHON_MAAVIDIM_KODMIM;
        public String YITRAT_PITZUIM_LELO_HITCHASHBENOT;
        public String KAYAM_RETZEF_PITZUIM_KITZBA;
        public String KAYAM_RETZEF_ZECHUYOT_PITZUIM;
    }

    public class PirteiOved {
        public String SUG_TOCHNIT_O_CHESHBON;
        public String MPR_MAASIK_BE_YATZRAN;
        public String STATUS_MAASIK;
        public String SUG_BAAL_HAPOLISA_SHE_EINO_HAMEVUTACH;
        public String MISPAR_BAAL_POLISA_SHEEINO_MEVUTAH;
        public String SHEM_BAAL_POLISA_SHEEINO_MEVUTAH;
    }

    public class PirteiHaasaka {
        public String KOD_CHISHUV_SACHAR_POLISA_O_HESHBON;
        public String SACHAR_POLISA;
        public String KOD_OFEN_HATZMADA;
        public String TAARICH_MASKORET;
        public String ZAKAUT_LELO_TNAI;
        public String SEIF_14;
        public String TAARICH_TCHILAT_TASHLUM;
    }

    public class Kisui {
        public String MISPAR_KISUI_BE_YATZRAN;
        public String SHEM_KISUI_YATZRAN;
        public String SUG_KISUI_ETZEL_YATZRAN;
        public String MISPAR_POLISA_O_HESHBON_NEGDI;
        public List<PirteiMevutach> PirteiMevutach;
        public SchumeiBituahYesodi SchumeiBituahYesodi;
        public PirteiKisuiBeMutzar PirteiKisuiBeMutzar;
        public List<PirteiTosafot> PirteiTosafot;
        public List<Mutav> Mutav;
        public KisuiBKerenPensia KisuiBKerenPensia;
        public List<hitpatchutpremia> hitpatchutpremia;
        public List<hanachmedureget> hanachmedureget;
    }

    public class PirteiMevutach {
        public String SUG_TEUDA;
        public String MISPAR_ZIHUY_LAKOACH;
    }

    public class KisuiBKerenPensia {
        public String ALUT_KISUI_NECHUT;
        public String ALUT_KISUI_PNS_SHRM_NECHE;
        public String SHEUR_KISUY_NECHUT;
        public String SACHAR_KOVEA_LE_NECHUT_VE_SHEERIM;
        public String TAARICH_MASKORET_NECHUT_VE_SHEERIM;
        public String SUG_VITOR_SHAERIM;
        public String SACH_PENSIAT_NECHUT;
        public String NECHUT_MITPATAHAT;
        public String VITUR_KISUY_BITUCHI;
        public String ALUT_KISUY_SHEERIM;
        public String SHIUR_KISUY_YATOM;
        public String KITZBAT_SHEERIM_LEALMAN_O_ALMANA;
        public String KITZBAT_SHEERIM_LEYATOM;
        public String KITZBAT_SHEERIM_LEHORE_NITMACH;
        public String TAARICH_VITOR_SHEERIM;
        public String TAARICH_CIUM_VITOR_SEERIM;
        public String SHIUR_KISUY_ALMAN_O_ALMANA;
        public String SHIUR_KISUY_HORE_NITMACH;
        public String GIL_PRISHA_LEPENSIYAT_ZIKNA;
        public String MISPAR_HODSHEI_HAVERUT_BEKEREN_HAPENSIYA;
        public String MISPAR_HODSHEI_HAVERUT_MITZ_BEKEREN_HAPENSIYA;
        public String MENAT_PENSIA_TZVURA;
        public String AHUZ_PENSIYA_TZVURA;
        public String TAARICH_TCHILAT_HAVERUT;
        public String TAARICH_ERECH_LANENTUNIM;
        public String HATAVA_BITUCHIT;
    }

    public class SchumeiBituahYesodi {
        public String KOD_MUTZAR_LEFI_KIDUD_ACHID_LAYESODI;
        public String SUG_HATZMADA_SCHUM_BITUAH;
        public String SUG_HATZMADA_DMEI_BITUAH;
        public String SUG_MASLUL_LEBITUAH;
        public String IND_SCHUM_BITUAH_KOLEL_CHISACHON;
        public String SCHUM_BITUACH_LEMASLUL;
        public String MISPAR_MASKOROT;
        public String ACHUZ_HAKTZAA_LE_CHISACHON;
        public String TIKRAT_GAG_HATAM_LEMIKRE_MAVET;
        public String SCHUM_BITUAH_LEMAVET;
    }

    public class PirteiKisuiBeMutzar {
        public String KOD_MIUTZAR_LAKISUY;
        public String SUG_MEVUTACH;
        public String SUG_KISUY_BITOCHI;
        public String TAARICH_TCHILAT_KISUY;
        public String TAARICH_TOM_KISUY;
        public String KOD_NISPACH_KISUY;
        public String SUG_ISUK;
        public String KOLEL_PRENZISA;
        public String KOLEL_SIUD;
        public String KITZBA_ZMUDA_LAMADAD;
        public String NACHUT_MITPATAHAT;
        public String BITUL_KIZUZ_MEMSHALTI;
        public String TAARICH_HAFSAKAT_TASHLUM;
        public String ACHUZ_ME_SCM_BTH_YESODI;
        public String ACHUZ_MESACHAR;
        public String OFEN_TASHLUM_SCHUM_BITUACH;
        public String SCHUM_BITUACH;
        public String TIKRAT_GAG_HATAM_LE_O_K_A;
        public String ACHUZ_HAGDALAT_GAG_HATAM_O_K_A;
        public String SCHUM_SHEUR;
        public String SCHUM_BITUH_KAVOA_MISHTANE;
        public String SHEUR_BITUH_KAVOA_MISHTANE;
        public String MESHALEM_HAKISUY;
        public String KOD_ISHUN;
        public String IND_CHITUM;
        public String TAARICH_CHITUM;
        public String HACHRAGA;
        public String SUG_HACHRAGA;
        public String TKUFAT_ACHSHARA;
        public String TKUFAT_HAMTANA_CHODASHIM;
        public String HANACHA;
        public String HATNAYA_LAHANACHA_DMEI_BITUAH;
        public String DMEI_BITUAH_LETASHLUM_BAPOAL;
        public String SUG_HANACHA_KISUY;
        public String SHIUR_HANACHA_BEKISUI;
        public String ERECH_HANACHA_BEKISUI;
        public String HANACHA_MEDUREGET;
        public String TNAEI_HANACHA;
        public String MOED_SIUM_TKUFAT_HANACHA;
        public String TADIRUT_SHINUY_DMEI_HABITUAH_BESHANIM;
        public String TAARICH_IDKUN_HABA_SHEL_DMEI_HABITUAH;
    }

    public class PirteiTosafot {
        public String TOSEFET_TAARIF;
        public String KOD_SUG_TOSEFET;
        public String SHEUR_TOSEFET;
        public String PROMIL_TOSEFET;
        public String TAARICH_TOM_TOSEFET;
    }

    public class Mutav {
        public String SUG_ZIHUY_MUTAV;
        public String KOD_ZIHUY_MUTAV;
        public String MISPAR_ZIHUY_MUTAV;
        public String SHEM_PRATI_MUTAV;
        public String SHEM_MISHPACHA_MUTAV;
        public String TAARICH_LEIDA_MUTAV;
        public String SUG_ZIKA;
        public String ACHUZ_MUTAV;
        public String HAGDARAT_MUTAV;
        public String MAHUT_MUTAV;
    }

    public class hitpatchutpremia {
        public String TCHILAT_TKUFA;
        public String TOM_TKUFA;
        public String PREMIA_ZFOYA;
    }

    public class hanachmedureget {
        public String TCHILAT_TKUFA;
        public String TOM_TKUFA;
        public String SHEUR_HANACHA;
        public String SCHUM_HANACHA;
    }

    public static MislakaWrapper parse(String jsonString) {
        return (MislakaWrapper) JSON.deserialize(
            jsonString,
            MislakaWrapper.class
        );
    }

    public static Id getProductRecordTypeId(String productType) {
        // Map productType values to their respective Developer Names
        Map<String, String> productTypeMap = new Map<String, String>{
            '1' => 'Executive_Insurance',
            '2' => 'Pension_Fund',
            '3' => 'Provident_Funds',
            '4' => 'Education_Fund',
            '5' => 'Savings_Plan',
            '6' => 'Loss_of_Working_Capacity',
            '7' => 'Mortgage_Risk',
            '8' => 'Risk',
            '9' => 'Investment_Provident_Fund',
            '10' => 'Savings_Plan'
        };

        // Get the Developer Name for the given productType
        String devName = productTypeMap.get(productType);

        if (String.isBlank(devName)) {
            devName = 'Risk';
        }

        // Retrieve the Record Type ID
        RecordTypeInfo rtInfo = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get(devName);

        if (rtInfo == null) {
            throw new IllegalArgumentException(
                'Record type not found for: ' + devName
            );
        }

        return rtInfo.getRecordTypeId();
    }
}