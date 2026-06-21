/**
 * @description Transforms Salesforce picklist values to 2Team API enum integers
 */
public without sharing class FormsEnumMapper {
    // SF Picklist → 2Team Integer for FamilyStatus
    private static final Map<String, Integer> FAMILY_STATUS_MAP = new Map<String, Integer>{
        'Married' => 1,
        'נשוי/אה' => 1,
        'Divorced' => 2,
        'גרוש/ה' => 2,
        'Widowed' => 3,
        'אלמן/ה' => 3,
        'Single' => 4,
        'רווק/ה' => 4,
        'Common Law' => 5,
        'ידועים בציבור' => 5
    };

    // SF Picklist → 2Team Integer for PersonalRelationType (Full enum 0-10)
    // NotSet=0, Spouse=1, Child=2, Other=3, MainClient=4, Beneficiary=5,
    // OtherPayer=6, SingleParent=7, Family=8, GrandParent=9, Sibling=10
    private static final Map<String, Integer> RELATION_TYPE_MAP = new Map<String, Integer>{
        'Spouse' => 1,
        'בן/בת זוג' => 1,
        'Parent-Child' => 2,
        'Child' => 2,
        'ילד/ה' => 2,
        'Other' => 3,
        'אחר' => 3,
        'MainClient' => 4,
        'Beneficiary' => 5,
        'מוטב' => 5,
        'OtherPayer' => 6,
        'משלם אחר' => 6,
        'SingleParent' => 7,
        'הורה יחיד' => 7,
        'Family' => 8,
        'משפחה' => 8,
        'GrandParent' => 9,
        'סב/סבתא' => 9,
        'Sibling' => 10,
        'אח/ות' => 10
    };

    // SF Picklist → 2Team Integer for FundStatus (Employment Status)
    // 0=Employee, 1=Freelancer, 2=Owner, 9999=ShowOnAnyFundStatus (all unmapped)
    private static final Map<String, Integer> FUND_STATUS_MAP = new Map<String, Integer>{
        'Employee' => 0,
        'שכיר' => 0,
        'Independent' => 1,
        'עצמאי' => 1,
        'Controlling Shareholder' => 2,
        'בעל שליטה' => 2
    };

    // Operation type constants
    public static final String OPERATION_CANCEL = '1';
    public static final String OPERATION_TRANSFER = '2';
    public static final String OPERATION_CHANGE = '3';
    public static final String OPERATION_TRANSFER_CANCEL = '4';
    public static final String OPERATION_NEW = '5';

    // Detected change type constants (LWC internal state, not sent to 2Team API)
    public static final String DETECTED_CHANGE = 'CHANGE';
    public static final String DETECTED_TRANSFER = 'TRANSFER';

    // PolicyPresetId constants
    public static final Integer POLICY_PRESET_RISK = 17; // PureRisk
    public static final Integer POLICY_PRESET_PENSION = 5; // NewPensionFund
    public static final Integer POLICY_PRESET_PROVIDENT_FUND = 10; // GemelFund (both Provident_Funds and Investment_Provident_Fund)
    public static final Integer POLICY_PRESET_EDUCATION_FUND = 9; // HishtalmutFund

    // PlanType constants — controls which form template 2Team renders
    public static final Integer PLAN_TYPE_PENSION = 1;
    public static final Integer PLAN_TYPE_EDUCATION_FUND = 7; // Hishtalmut
    public static final Integer PLAN_TYPE_PROVIDENT_FUND = 8; // Gemel
    public static final Integer PLAN_TYPE_RISK = 1; // TODO: confirm with 2Team Risk example payload

    // PolicyStatusId constants
    public static final Integer POLICY_STATUS_NEW = 1;
    public static final Integer POLICY_STATUS_EXISTS = 2;
    public static final Integer POLICY_STATUS_CLEARED = 3;
    public static final Integer POLICY_STATUS_CANCELED = 11;

    // SF Life__Policy__c.Policy_Status__c picklist value → 2Team API PolicyStatusId
    // SF: 1=Active, 2=Frozen/Inactive, 3=Canceled, 4=Temporary Risk
    // API: 1=New, 2=Exists, 3=Cleared, 11=Canceled
    private static final Map<String, Integer> SF_POLICY_STATUS_TO_API_MAP = new Map<String, Integer>{
        '1' => POLICY_STATUS_EXISTS, // Active → Exists (2)
        '2' => POLICY_STATUS_CLEARED, // Frozen/Inactive → Cleared (3)
        '3' => POLICY_STATUS_CANCELED, // Canceled → Canceled (11)
        '4' => POLICY_STATUS_EXISTS // Temporary Risk → Exists (2) — TemporaryRisk flag set separately
    };

    /**
     * @description Map SF Marital Status to 2Team FamilyStatus enum
     * @param sfValue Salesforce picklist value
     * @return Integer enum value (1-5), defaults to 4 (Single)
     */
    public static Integer mapFamilyStatus(String sfValue) {
        return FAMILY_STATUS_MAP.containsKey(sfValue)
            ? FAMILY_STATUS_MAP.get(sfValue)
            : 4; // Default to Single
    }

    /**
     * @description Map SF Relation Type to 2Team PersonalRelationType enum
     * @param sfValue Salesforce picklist value
     * @return Integer enum value (0-10), defaults to 0 (NotSet)
     */
    public static Integer mapRelationType(String sfValue) {
        return RELATION_TYPE_MAP.containsKey(sfValue)
            ? RELATION_TYPE_MAP.get(sfValue)
            : 0; // Default to NotSet
    }

    /**
     * @description Map SF Gender Identity to 2Team IsMale boolean
     * @param genderIdentity Salesforce GenderIdentity value
     * @return Boolean true for Male, false otherwise
     */
    public static Boolean mapGenderToIsMale(String genderIdentity) {
        return genderIdentity == 'Male' ||
            genderIdentity == 'זכר' ||
            genderIdentity == '1';
    }

    /**
     * @description Map SF Employment Status to 2Team FundStatus enum integer.
     * Returns 9999 (ShowOnAnyFundStatus) for null or unmapped values.
     * Callers should use SalaryCode fallback when 9999 is undesirable.
     * @param sfValue Salesforce Employment Status picklist value
     * @return Integer enum value (0=Employee, 1=Freelancer, 2=Owner, 9999=ShowOnAnyFundStatus)
     */
    public static Integer mapFundStatus(String sfValue) {
        return FUND_STATUS_MAP.containsKey(sfValue)
            ? FUND_STATUS_MAP.get(sfValue)
            : 9999; // Default to ShowOnAnyFundStatus for unmapped values
    }

    /**
     * @description Map SF Smoker field to 2Team IsSmoking boolean
     * @param smokerValue Salesforce smoker field value
     * @return Boolean true if smoker, false otherwise
     */
    public static Boolean mapSmokerToIsSmoking(String smokerValue) {
        return smokerValue == 'Yes' ||
            smokerValue == 'כן' ||
            smokerValue == 'true';
    }

    /**
     * @description Get PolicyPresetId based on policy type
     * @param policyType 'Risk' or 'Pension'
     * @return Integer PolicyPresetId (17 for Risk, 5 for Pension)
     */
    public static Integer getPolicyPresetId(String policyType) {
        return policyType == 'Risk'
            ? POLICY_PRESET_RISK
            : POLICY_PRESET_PENSION;
    }

    /**
     * @description Map operation type to PolicyStatusId for the NEW/replacement policy
     * @param operationType Operation type code ('1'=Cancel, '2'=Transfer, '3'=Change, '5'=New)
     * @return Integer PolicyStatusId (1=New, 2=Exists, 3=Cleared, 11=Canceled)
     */
    public static Integer getPolicyStatusIdByOperationType(
        String operationType
    ) {
        if (operationType == OPERATION_NEW) {
            return POLICY_STATUS_NEW; // 1 - brand new policy
        } else if (operationType == OPERATION_TRANSFER) {
            return POLICY_STATUS_EXISTS; // 2
        } else if (operationType == OPERATION_CHANGE) {
            return POLICY_STATUS_NEW; // 1 - new replacement policy in a Change operation
        } else if (operationType == OPERATION_CANCEL) {
            return POLICY_STATUS_CANCELED; // 11
        }
        return POLICY_STATUS_NEW; // Default to New
    }

    /**
     * @description Map SF Life__Policy__c.Policy_Status__c to 2Team API PolicyStatusId.
     * Used for the existing/current policy in CHANGE operations to reflect its actual SF status.
     * Temporary Risk (SF '4') maps to Exists (2) — the TemporaryRisk boolean flag is set separately.
     * @param sfPolicyStatus SF Policy_Status__c picklist value as string ('1'–'4')
     * @return Integer PolicyStatusId (2=Exists, 3=Cleared, 11=Canceled), defaults to Exists
     */
    public static Integer mapSfPolicyStatusToApiStatusId(
        String sfPolicyStatus
    ) {
        return SF_POLICY_STATUS_TO_API_MAP.containsKey(sfPolicyStatus)
            ? SF_POLICY_STATUS_TO_API_MAP.get(sfPolicyStatus)
            : POLICY_STATUS_EXISTS;
    }

    /**
     * @description Determine if a SF policy status represents Temporary Risk.
     * Used to set the TemporaryRisk boolean field independently of PolicyStatusId.
     * @param sfPolicyStatus SF Policy_Status__c picklist value as string
     * @return Boolean true only when sfPolicyStatus == '4' (Temporary Risk)
     */
    public static Boolean isTemporaryRisk(String sfPolicyStatus) {
        return sfPolicyStatus == '4';
    }

    /**
     * @description Convert YYYY-MM-DD (HTML date input) to ISO 8601 with Israel timezone
     * @param yyyymmdd Date string in YYYY-MM-DD format (as returned by LWC lightning-input type="date")
     * @return String ISO 8601 formatted date with +02:00 timezone, or null if blank/invalid
     */
    public static String convertISODateFormat(String yyyymmdd) {
        if (String.isBlank(yyyymmdd)) {
            return null;
        }
        List<String> parts = yyyymmdd.split('-');
        if (parts.size() != 3) {
            return null;
        }
        // YYYY-MM-DD → YYYY-MM-DDT00:00:00+02:00
        return String.format(
            '{0}-{1}-{2}T00:00:00+02:00',
            new List<String>{ parts[0], parts[1], parts[2] }
        );
    }

    /**
     * @description Convert a date string to ISO 8601 with Israel timezone.
     * Accepts both DD/MM/YYYY (LWC-formatted form input) and YYYY-MM-DD
     * (Apex Date primitive marshalled to LWC and shipped back unchanged
     * via existedPolicyForm). Returns null on blank or unrecognised input.
     * @param value Date string in DD/MM/YYYY or YYYY-MM-DD format
     * @return String ISO 8601 formatted date with +02:00 timezone, or null
     */
    public static String convertDateFormat(String value) {
        if (String.isBlank(value)) {
            return null;
        }

        if (value.contains('/')) {
            List<String> parts = value.split('/');
            if (parts.size() != 3) {
                return null;
            }
            // DD/MM/YYYY → YYYY-MM-DDT00:00:00+02:00
            return String.format(
                '{0}-{1}-{2}T00:00:00+02:00',
                new List<String>{ parts[2], parts[1], parts[0] }
            );
        }

        if (value.contains('-')) {
            List<String> parts = value.split('-');
            if (parts.size() != 3) {
                return null;
            }
            // YYYY-MM-DD → YYYY-MM-DDT00:00:00+02:00
            return String.format(
                '{0}-{1}-{2}T00:00:00+02:00',
                new List<String>{ parts[0], parts[1], parts[2] }
            );
        }

        return null;
    }

    /**
     * @description Format Salesforce Date to ISO 8601 with Israel timezone
     * @param d Salesforce Date
     * @return String ISO 8601 formatted date with +02:00 timezone
     */
    public static String formatDateISO(Date d) {
        if (d == null) {
            return null;
        }
        return DateTime.newInstance(d, Time.newInstance(0, 0, 0, 0))
            .format('yyyy-MM-dd\'T\'HH:mm:ss\'+02:00\'');
    }

    /**
     * @description Format today's date to ISO 8601 with Israel timezone
     * @return String Today's date in ISO 8601 format with +02:00 timezone
     */
    public static String formatTodayISO() {
        return formatDateISO(Date.today());
    }

    /**
     * @description Convert any value to Integer (for int/byte fields)
     * Handles String, Decimal, and Integer types from calculator input or SF fields
     * @param value Object to convert (String, Decimal, Integer, or null)
     * @return Integer value or null if conversion fails
     */
    public static Integer toInteger(Object value) {
        if (value == null) {
            return null;
        }
        if (value instanceof Integer) {
            return (Integer) value;
        }
        if (value instanceof Decimal) {
            return ((Decimal) value).intValue();
        }
        try {
            return Integer.valueOf(String.valueOf(value));
        } catch (Exception e) {
            return null;
        }
    }

    /**
     * @description Convert any value to Integer with default fallback
     * @param value Object to convert (String, Decimal, Integer, or null)
     * @param defaultVal Default value to return if conversion fails or value is null
     * @return Integer value or defaultVal if conversion fails
     */
    public static Integer toIntegerOrDefault(Object value, Integer defaultVal) {
        Integer result = toInteger(value);
        return result != null ? result : defaultVal;
    }

    /**
     * @description Convert any value to Decimal (for decimal fields)
     * Handles String, Integer, and Decimal types from calculator input or SF fields
     * @param value Object to convert (String, Integer, Decimal, or null)
     * @return Decimal value or null if conversion fails
     */
    public static Decimal toDecimal(Object value) {
        if (value == null) {
            return null;
        }
        if (value instanceof Decimal) {
            return (Decimal) value;
        }
        if (value instanceof Integer) {
            return Decimal.valueOf((Integer) value);
        }
        try {
            return Decimal.valueOf(String.valueOf(value));
        } catch (Exception e) {
            return null;
        }
    }

    /**
     * @description Convert any value to Decimal with default fallback
     * @param value Object to convert (String, Integer, Decimal, or null)
     * @param defaultVal Default value to return if conversion fails or value is null
     * @return Decimal value or defaultVal if conversion fails
     */
    public static Decimal toDecimalOrDefault(Object value, Decimal defaultVal) {
        Decimal result = toDecimal(value);
        return result != null ? result : defaultVal;
    }

    /**
     * @description Convert any value to String with default fallback
     * @param value Object to convert (String or any other type, or null)
     * @param defaultVal Default value to return if value is null or blank
     * @return String value or defaultVal if value is null/blank
     */
    public static String toStringOrDefault(Object value, String defaultVal) {
        if (value == null) {
            return defaultVal;
        }
        String strValue = String.valueOf(value);
        return String.isBlank(strValue) ? defaultVal : strValue;
    }
}