public class MislakaEventWrapper {
    public class main {
        public KoteretKovetz KoteretKovetz;
        public GufHamimshak GufHamimshak;
        public ReshumatSgira reshumatSgira;
    }

    public class KoteretKovetz {
        public String SUG_MIMSHAK;
        public String MISPAR_GIRSAT_XML;
        public String TAARICH_BITZUA;
        public String KOD_SVIVAT_AVODA;
        public String MISPAR_HAKOVETZ;
        public String MISPAR_SIDURI;
        public NetuneiGoremSholech NetuneiGoremSholech;
        public NetuneiGoremNimaan NetuneiGoremNimaan;
    }

    public class NetuneiGoremSholech {
        public String KOD_SHOLECH;
        public String SUG_MEZAHE_SHOLECH;
        public String MISPAR_ZIHUI_SHOLECH;
        public String SHEM_GOREM_SHOLECH;
        public String SHEM_PRATI_ISH_KESHER_SHOLECH;
        public String SHEM_MISHPACHA_ISH_KESHER_SHOLECH;
        public String MISPAR_TELEPHONE_KAVI_ISH_KESHER_SHOLECH;
        public String E_MAIL_ISH_KESHER_SHOLECH;
        public String MISPAR_CELLULARI_ISH_KESHER_SHOLECH;
        public String MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN;
    }

    public class NetuneiGoremNimaan {
        public String KOD_NIMAAN;
        public String SUG_MEZAHE_NIMAAN;
        public String MISPAR_ZIHUI_NIMAAN;
        public String MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN;
    }

    public class GufHamimshak {
        public YeshutGoremPoneLemislaka YeshutGoremPoneLemislaka;
    }

    public class YeshutGoremPoneLemislaka {
        public String SUG_PONE;
        public String SUG_KOD_MEZAHE_PONE;
        public String MISPAR_MEZAHE_PONE;
        public String SHEM_GOREM_PONE;
        public String MISPAR_MEZAHE_METAFEL;
        public String SHEM_PRATI_PONE_LEMISLAKA;
        public String SHEM_MISHPACHA_PONE_LEMISLAKA;
        public String MISPAR_TELEPHONE_KAVI_PONE_LEMISLAKA;
        public String E_MAIL_PONE_LEMISLAKA;
        public String MISPAR_CELLULARI;
        public String MISPAR_ZIHUI_PNIMI_ETZEL_YATZRAN;
        public YeshutLakoachMeidaBsisi YeshutLakoachMeidaBsisi;
    }

    public class YeshutLakoachMeidaBsisi {
        public String SUG_LAKOACH;
        public String SUG_MEZAHE_LAKOACH;
        public String MISPAR_MEZAHE_LAKOACH;
        public String SHEM_PRATI_LAKOACH;
        public String SHEM_MISHPACHA_LAKOACH;
        public String SHEM_MAASIK;
        public String KOD_MEZAHE_MAASIK_ETZEL_YATZRAN;
        public String KOD_MEDINA;
        public String TAARICH_LEIDA;
        public Eirua Eirua;
    }

    public class Eirua {
        public KodEirua KodEirua;
    }

    public class KodEirua {
        public String KOD_EIRUA;
        public String MISPAR_MEZAHE_RESHUMA;
        public String MISPAR_MISLAKA;
        public String MISPAR_MISLAKA_LPNIIYA_CHOZORET;
        public String OFEN_HAAVARAT_MEIDA_MIMISLLAKA_LELAKOACH;
        public String TAARICH_NECHONUT_MEIDA;
        public String MAANE_ACHZAKOT;
        public String DOCH_BEINAIM;
        public String MISPAR_MISLAKA_LEBITUL;
        public String BAKASHA_MITMASHECHET;
        public String TADIRUT_BAKASHA;
        public String HAZHARAT_MAASIK_H_P_KASUR;
        public String ISUR_OVED_PIZUIM;
        public String RIANUN_FISHING;
        public String KOD_ZIHUI_OVED_BAMISLAKA;
        public String ZIHUI_HOSHECH_BAMISLAKA;
        public String NITAN_LEYADEA_BAAL_RISHAYON;
        public String ASMACHTA_MISLAKA;
        public String RESERVA_MISLAKA;
        public YipuiKoach YipuiKoach;
        public mismachim mismachim;
        public List<Mutzar> MutzarList;
    }

    public class YipuiKoach {
        public BakashatMefitzLeinianYipuiKoach BakashatMefitzLeinianYipuiKoach;
        public AchragotVeharshot AchragotVeharshot;
    }

    public class BakashatMefitzLeinianYipuiKoach {
        public String TZURAF_MISMACH_YIPUI_KOACH;
        public String KOD_ZIHUI_YIPUI_KOACH_BEMISLAKA;
        public String MISMACH_ZIHUI;
        public String SUG_BAKASHAT_MEFITZ_LEEINIAN_YIPUI_KOACH;
        public String KAYAM_MUTZAR_MUCHRAG;
        public String TAARICH_CHTIMA_LAKOACH;
        public String TAARICH_CHTIMA_BAAL_RISHAION;
        public String TOKEF_YIPUI_KOACH;
        public String MOED_PKIHA;
        public String HARSHAA_LEMASHKANTA;
        public String ATAR_MEUVTACH;
        public String ERETZ;
        public String SHEM_YISHUV;
        public String SEMEL_YESHUV;
        public String SHEM_RECHOV;
        public String MISPAR_BAIT;
        public String MISPAR_KNISA;
        public String MISPAR_DIRA;
        public String MIKUD;
        public String TA_DOAR;
        public String NISPACH_D;
        public String BITUL_ARSHAA;
        public String SUG_RISHAYON;
        public String MISPAR_RISHAYON;
        public String MISPAR_SOHEN_PNIMI_ETZEL_MOSDI;
    }

    public class AchragotVeharshot {
    }

    public class mismachim {
    }

    public class ReshumatSgira {
        public String MISPAR_YESHUYUT_LAKOACH_BAKOVETZ;
        public String MISPAR_BAKASHOT;
    }

    public class Mutzar {
        public NetuneiMutzar NetuneiMutzar;
    }

    public class NetuneiMutzar {
        public String KOD_MEZAHE_YATZRAN;
        public String SUG_MUTZAR_PENSIONI;
    }
}