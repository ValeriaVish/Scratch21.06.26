public class FeedbackWrapper {
    public class MislakaFeedbackPayload {
        public String loadKey;
        public MislakaFeedback feedbackData;
    }

    public class MislakaFeedback {
        public String MISPAR_MEZAHE_PONE;
        public String SUG_MIMSHAK_LEGABAV_MUAVAR_HIZUN_CHOZER;
        public String SHEM_HAKOVETZ;
        public String MISPAR_HAKOVETZ;
        public String RAMAT_MASHOV;
        public String SUG_MASHOV;
        public String SUG_DIVUACH;
        public String KAMUT_RESHUMOT_TKINOT;
        public String KAMUT_RESHUMOT_KOLEL;
        public List<MashovBeramatReshuma> MashovBeramatReshuma;
        public MashovBeramatKovetz MashovBeramatKovetz;
    }

    public class MashovBeramatKovetz {
        public String KOD_SHGIHA;
        public PerutShgihaBeramatKovetz PerutShgihaBeramatKovetz;
    }

    public class PerutShgihaBeramatKovetz {
        public String PERUT_SHGIHA_BERAMAT_KOVETZ;
    }

    public class MashovBeramatReshuma {
        public String MISPAR_MISLAKA;
        public String MISPAR_MEZAHE_RESHUMA;
        public String STATUS_RESHUMA;
        public String KOD_SHGIHA_BERAMAT_RESHUMA;
        public MaaneMiYazran MaaneMiYazran;
        public PerutShgihaBeramatReshuma PerutShgihaBeramatReshuma;
    }

    public class MaaneMiYazran {
        public String MAANE_BERAMAT_RESHUMA;
    }

    public class PerutShgihaBeramatReshuma {
        public String PERUT_SHGIHA_BERAMAT_RESHUMA;
    }

    public static Load_Identifier__c getLog(String value, String devName) {
        String searchValue = value != null ? value : '/';

        Id eventRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
            .get(devName)
            .getRecordTypeId();

        List<Load_Identifier__c> logs = [
            SELECT
                Id,
                Name,
                File_Name__c,
                Mislaka_Number__c,
                Insured_Person__c,
                Potential__c
            FROM Load_Identifier__c
            WHERE
                File_Name__c = :value
                OR Mislaka_Number__c = :value
                OR Id = :value
            LIMIT 1
        ];

        if (!logs.isEmpty()) {
            return logs[0];
        }
        return null;
    }
}