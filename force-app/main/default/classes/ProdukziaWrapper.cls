public class ProdukziaWrapper {
    public class PoliciesRequest {
        public String loadIdentifierId;
        public String carrierId;
        public Boolean isElementary;
        public String chunkId; // Sprint 4.2 idempotency key
        public String schemaVersion; // Sprint 5.3 (e.g. "v1")
        public List<PolicyPayload> payloadData;
    }

    public class PolicyPayload {
        public String MPR_MEFITZ_BE_YATZRAN;
        public String MISPAR_POLISA_O_HESHBON;
        public String MISPAR_POLISA_NAKI;
        public String SHEM_TOCHNIT;
        public String SUG_MUTZAR_PENSIONI;
        public String MISGERET_MAS;
        public String SUG_POLISA;
        public String STATUS_POLISA_O_CHESHBON;
        public String TAARICH_IDKUN_STATUS;
        public String TAARICH_HITZTARFUT_MUTZAR;
        public String TAARICH_ZMAN_PIRAON;
        public String TAARICH_TCHILAT_KISUY;
        public String TAARICH_TOM_KISUY;
        public String KOD_HISHUV;
        public String TADIRUT_TASHLOM;
        public String KOD_HAZMADA;
        public String MADAD_HOTZAA;
        public String KOD_GVIA;
        public String YOM_GVIA;
        public String HODESH_BASIS_TASHLOM;
        public String GOREM_POLISA;
        public String KOD_MESHALEM_POLISA;
        public String KOD_BANK_MEYUHAD;
        public String MISLAKA;
        public String HESHBON_BANK;
        public String PREMIUM;
        public String NET_PREMIUM;
        public String TAX;
        public String STAMP_DUTY;
        public String ADDITIONAL;
        public String COMMISSION;
        public String FIRE_LEVY;
        public String SCHUM_BITUACH;
        public String KOD_BAALOT;
        public String MASKORET_MEVUTAH;
        public String MASKORET_MEVUTAH_SECONDARY;
        public String AHUZ_PIDION_MEYUHAD;
        public String TAARICH_HATZAA;
        public String TAARICH_PRODUKZIA;
        public String TAARICH_MAKOR;
        public String MISPAR_HESBON;
        public String GIRSAT_TOSEFET;
        public String ANAF_BITUACH;
        public String ANAF_BITUACH_NAME;
        public String ANAF_MISHI;
        public String SUG_MEZAHE;
        public String ACHUZ_SOCHNUT;
        // Classification
        public String HEADER_BRANCH;
        public String RECORD_TYPE;
        // Vehicle
        public String MISPAR_RECHEV;
        public String SHNAT_YITZUR_RECHEV;
        public String DEGEM_RECHEV;
        public String KOD_RECHEV;
        public String MISPAR_SHLADA;
        public YeshutLakoach YeshutLakoach;
        public YeshutMevutach YeshutMevutach;
        public List<Kisui> Kisuim;
        // Elementary redesign: Lambda emits one endorsement entry per rec01
        // instance (no longer collapsed). AGGREGATION_MODE: 'delta' | 'snapshot'
        // | 'unknown'.
        public String AGGREGATION_MODE;
        public List<Endorsement> endorsements;

        public void normalizeIds() {
            if (YeshutLakoach != null) {
                YeshutLakoach.MISPAR_ZIHUY_LAKOACH = padNationalId(YeshutLakoach.MISPAR_ZIHUY_LAKOACH);
            }
            if (YeshutMevutach != null) {
                YeshutMevutach.MISPAR_ZIHUY_LAKOACH = padNationalId(YeshutMevutach.MISPAR_ZIHUY_LAKOACH);
                YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY = padNationalId(YeshutMevutach.MISPAR_ZIHUY_LAKOACH_SECONDARY);
            }
            if (Kisuim != null) {
                for (Kisui k : Kisuim) {
                    if (k.YeshutMevutach != null) {
                        k.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = padNationalId(k.YeshutMevutach.MISPAR_ZIHUY_LAKOACH);
                    }
                }
            }
        }

        private String padNationalId(String id) {
            if (String.isBlank(id)) return id;
            String t = id.trim();
            // Zero-fill any numeric id shorter than 9 digits to the canonical
            // 9-digit Israeli form. Carrier exports frequently drop one or more
            // leading zeros (id stored as an integer); a sub-9-digit id then
            // fails the Contact National_ID_Must_Be_9_Digits validation rule.
            if (t.isNumeric() && t.length() < 9) {
                while (t.length() < 9) {
                    t = '0' + t;
                }
                return t;
            }
            return t;
        }
    }

    public class Endorsement {
        public String GIRSAT_TOSEFET; // tosefet version
        public String PREMIUM; // this instance's signed rec30 grand total (carrier-correct code)
        public String NET_PREMIUM;
        public String TAX;
        public String STAMP_DUTY;
        public String ADDITIONAL;
        public String COMMISSION;
        public String FIRE_LEVY;
        public String TAARICH_PRODUKZIA; // produkzia/endorsement date
        public String TAARICH_TCHILAT_KISUY; // coverage start
        public String STATUS_POLISA_O_CHESHBON; // status (drives Cancellation)
        public String MISPAR_HESBON;
    }

    public class YeshutLakoach {
        public String MISPAR_ZIHUY_LAKOACH;
        public String SHEM_PRATI;
        public String SHEM_MISHPACHA;
    }

    public class YeshutMevutach {
        public String MISPAR_ZIHUY_LAKOACH;
        public String MISPAR_ZIHUY_LAKOACH_SECONDARY;
        public String SHEM_PRATI;
        public String SHEM_PRATI_SECONDARY;
        public String SHEM_MISHPACHA;
        public String SHEM_RECHOV;
        public String MISPAR_BAIT;
        public String KNISA;
        public String SHEM_YISHUV;
        public String MIKUD;
        public String MISPAR_TELEPHONE_KAVI;
        public String TAARICH_LEYDA;
        public String TAARICH_LEYDA_SECONDARY;
        public String MIN;
        public String MIN_SECONDARY;
        public String MIKTZOA;
        public String MIKTZOA_SECONDERY;
        public String KOD_ISHUN;
        public String KOD_SIKUN_MEVUTAH;
        public String MISLAKA;
        public String HESHBON_BANK;
        public String TAARICH_HITKASHRUT;
        public String MISPAR_MAHLAKA;
        public String SHEM_HANIMAAN;
        public String SHEM_RECHOV_SECONDARY;
        public String MISPAR_BAIT_SECONDARY;
        public String KNISA_SECONDARY;
        public String SHEM_YISHUV_SECONDARY;
        public String MIKUD_SECONDARY;
        public String MISPAR_TELEPHONE_KAVI_SECONDARY;
        public String KOD_MIKTZUAA;
        public String E_MAIL;
    }

    public class Kisui {
        // Added fields for Kisuim
        public String SHEM_KISUI_YATZRAN;
        public String KOD_NISPACH_KISUY;
        public String TAARICH_TCHILAT_KISUY;
        public String TAARICH_TOM_KISUY;
        public String GIRSAT_TAARIFIM;
        public String KOD_BAHLOT;
        public String PREMIUM_MEYUHEDET;
        public String GIL_KNISA;
        public String SCHUM_BITUACH;
        public String SCHUM_LEMIKRE_MAVAT;
        public String SHIUR_PREMIUM_LELO_TOSAFOT;
        public String SHIUR_PREMIUM_SACH;
        public String PREMIUM_SHNATIT_SACH;
        public String PREMIUM;
        public String MESHECH_BITUH_BESHANIM;
        public String MESHECH_TASHLUM_PREMIUM_BESHANIM;
        public String KOD_MESHALEM_HATAARIF;
        public String TKUFAT_HAMARA_BESHANIM;
        public String TOSEFET_REFUIT_BEAHUZIM;
        public String SHIUER_TOSEFET_MIKTZOIT;
        public String AHUZ_RIBIT_LEHISACHON;
        public String SCHUM_LEGIMLAOT;
        public String MISPAR_GIMLAOT_LETASHLUM_BEMIKRE_MAVET;
        public String MISPAR_HODSHEI_HAMTANA_BESHALAV;
        public String STATUS;
        public String TAARICH_STATUS;
        public String TAARICH_PRODUKZIA_SHEBO_NIFTAH_TAARIF;
        public String KOD_ISHUN;
        public String SCHUM_BITUH_HONI;
        public String SUG_MEVUTACH;
        public YeshutMevutach YeshutMevutach;
    }

    // Carrier list is loaded once per transaction and reused across every
    // policy in a batch — turns up to N+1 queries (one per policy) into a
    // single SOQL and lets the normalized fallback below run in memory.
    @TestVisible
    private static List<Account> cachedCarriers;

    private static List<Account> getAllCarriers() {
        if (cachedCarriers == null) {
            Id carrierRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();
            cachedCarriers = [
                SELECT Id, Name, Vat_Number__c
                FROM Account
                WHERE RecordTypeId = :carrierRecordTypeId
            ];
        }
        return cachedCarriers;
    }

    /**
     * Resolves a carrier Account from a free-form COMPANY string sent by
     * upstream sources (Har Habituch, Produkzia files, etc.).
     *
     * Match order:
     * 1. Exact VAT number match.
     * 2. Substring match on Account.Name (preserves the original LIKE behavior).
     * 3. Normalized substring match — strips whitespace and Hebrew/ASCII
     *    punctuation from both sides before comparing. Handles drift like
     *    "איי. די. איי. חברה לביטוח בע\"מ" (Har Habituch) vs
     *    "איי.די.איי. חברה לביטוח בע\"מ" (BMC Account) where the only
     *    difference is the spaces between the periods in the initials.
     *
     * Returns null when nothing matches — callers must handle that explicitly
     * (the previous placeholder VAT '100000009' fallback silently masked
     * unmatched carriers and is intentionally removed).
     */
    // Bidirectional VAT aliases for companies that have two known VAT numbers
    // (e.g. LWC dropdown vs. what is actually stored on the Account record).
    // Both directions are listed so the lookup succeeds regardless of which VAT
    // the SF org uses on the Account.
    private static final Map<String, String> VAT_ALIASES = new Map<String, String>{
        '512237744' => '520004896', // מגדל (LWC) ↔ מגדל (Life system)
        '520004896' => '512237744',
        '513741017' => '520030677', // איילון (LWC) ↔ איילון (Life system)
        '520030677' => '513741017'
    };

    public static Account getCarrierId(String value) {
        if (String.isBlank(value)) {
            return null;
        }
        List<Account> carriers = getAllCarriers();
        if (carriers.isEmpty()) {
            return null;
        }

        Account substringHit;
        for (Account a : carriers) {
            if (a.Vat_Number__c == value) {
                return a;
            }
            if (
                substringHit == null &&
                String.isNotBlank(a.Name) &&
                a.Name.contains(value)
            ) {
                substringHit = a;
            }
        }
        if (substringHit != null) {
            return substringHit;
        }

        // Try known VAT alias (handles LWC ↔ SF Account VAT discrepancies)
        String aliasVat = VAT_ALIASES.get(value);
        if (String.isNotBlank(aliasVat)) {
            for (Account a : carriers) {
                if (a.Vat_Number__c == aliasVat) {
                    return a;
                }
            }
        }

        String needle = normalizeCarrierName(value);
        if (String.isBlank(needle)) {
            return null;
        }
        for (Account a : carriers) {
            String haystack = normalizeCarrierName(a.Name);
            if (String.isNotBlank(haystack) && haystack.contains(needle)) {
                return a;
            }
        }
        return null;
    }

    @TestVisible
    private static String normalizeCarrierName(String s) {
        if (s == null) {
            return null;
        }
        // Strip whitespace, common punctuation, ASCII + Hebrew quote marks
        // and apostrophes. Lowercase to handle ASCII names like "Cooper Ninve".
        return s.replaceAll('\\s', '')
            .replaceAll('[.,\\-()]', '')
            .replaceAll('["״“”]', '')
            .replaceAll('[\'׳‘’]', '')
            .toLowerCase();
    }

    public static ProdukziaWrapper.PoliciesRequest parse(String jsonString) {
        return (ProdukziaWrapper.PoliciesRequest) JSON.deserialize(
            jsonString,
            ProdukziaWrapper.PoliciesRequest.class
        );
    }
}