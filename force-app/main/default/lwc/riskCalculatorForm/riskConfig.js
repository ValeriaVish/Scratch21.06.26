// Risk Calculator Configuration
// Defines form fields, sections, producer-risk mappings, and constants

// 2Team API constants
export const API_POLICY_PRESET_ID = 17;
export const API_DEFAULT_RETIRE_AGE = 75;
export const API_MIN_RETIRE_AGE = 18;
export const API_MAX_RETIRE_AGE = 120;
export const API_DISCOUNT_COVER_ID = 101;
export const API_NULL_DATE_PLACEHOLDER = '0001-01-01T00:00:00';

// Salesforce picklist values — marital status
export const SF_FAMILY_STATE_SINGLE = '1';
export const SF_FAMILY_STATE_MARRIED = '2';

// Salesforce picklist values — coverage waiver (Coverage_Waiver__c)
export const SF_IS_RELEASE_YES = 'יש';

// 2Team API gender integer values
export const API_GENDER_MALE = 1;
export const API_GENDER_FEMALE = 2;
export const API_GENDER_UNSPECIFIED = 0;

export const FORM_FIELDS = {
    policyNumber: {
        key: 'policyNumber',
        label: { he: 'מספר פוליסה', en: 'Policy Number' },
        type: 'text',
        required: true,
        section: 'product',
        order: 0.5
    },
    ProducerID: {
        key: 'ProducerID',
        label: { he: 'יצרן', en: 'Producer' },
        type: 'combobox',
        required: true,
        section: 'product',
        order: 1
    },
    RiskType: {
        key: 'RiskType',
        label: { he: 'סוג מוצר', en: 'Risk Type' },
        type: 'combobox',
        required: true,
        dependsOn: 'ProducerID',
        section: 'product',
        order: 2
    },
    Gender: {
        key: 'Gender',
        label: { he: 'מין', en: 'Gender' },
        type: 'combobox',
        required: true,
        section: 'client',
        order: 3
    },
    BirthDate: {
        key: 'BirthDate',
        label: { he: 'תאריך לידה', en: 'Birth Date' },
        type: 'date',
        required: true,
        section: 'client',
        order: 4
    },
    Profession: {
        key: 'Profession',
        label: { he: 'מקצוע', en: 'Profession' },
        type: 'profession-search',
        required: false,
        section: 'client',
        order: 4.5
    },
    IsSmoking: {
        key: 'IsSmoking',
        label: { he: 'מעשן', en: 'Smoker' },
        type: 'checkbox',
        required: false,
        section: 'client',
        order: 5
    },
    FamilyState: {
        key: 'FamilyState',
        label: { he: 'מצב משפחתי', en: 'Marital Status' },
        type: 'combobox',
        required: true,
        section: 'client',
        order: 6
    },
    JoinDate: {
        key: 'JoinDate',
        label: { he: 'תאריך הצטרפות', en: 'Join Date' },
        type: 'date',
        required: true,
        section: 'client',
        order: 7
    },
    RetireAge: {
        key: 'RetireAge',
        label: { he: 'גיל פרישה', en: 'Retirement Age' },
        type: 'number',
        required: true,
        defaultValue: API_DEFAULT_RETIRE_AGE,
        max: API_MAX_RETIRE_AGE,
        section: 'client',
        order: 8
    },
    LifeInsuranceAmount: {
        key: 'LifeInsuranceAmount',
        label: { he: 'סכום ביטוח חיים', en: 'Life Insurance Amount' },
        type: 'number',
        required: true,
        section: 'coverage',
        order: 10
    },
    IsRelease: {
        key: 'IsRelease',
        label: { he: 'שחרור מפרמיה', en: 'Premium Waiver' },
        type: 'checkbox',
        required: false,
        section: 'coverage',
        order: 11
    },
    MedicalSupplement: {
        key: 'MedicalSupplement',
        label: { he: 'תוספת רפואית (%)', en: 'Medical Supplement (%)' },
        type: 'number',
        required: false,
        section: 'supplements',
        order: 12,
        isPercentage: true
    }
};

export const SECTIONS = [
    {
        id: 'product',
        label: { he: 'פרטי מוצר', en: 'Product Details' },
        order: 1
    },
    {
        id: 'client',
        label: { he: 'פרטי מבוטח', en: 'Client Details' },
        order: 2
    },
    {
        id: 'coverage',
        label: { he: 'כיסויים', en: 'Coverage' },
        order: 4
    },
    {
        id: 'supplements',
        label: { he: 'תוספות', en: 'Supplements' },
        order: 5
    },
    {
        id: 'discounts',
        label: { he: 'הנחות', en: 'Discounts' },
        order: 6
    }
];
// TODO: Ayalon ProducerID in ORG is 9, in 2Team is 5 - need to fix in ORG otherwise it will be filtered out
// Producer ID → Risk Type mapping
// Based on 2Team API documentation
export const PRODUCER_RISK_MAP = {
    1: [
        // Phoenix - הפניקס
        { value: '1', label: 'ריסק 1' },
        { value: '2', label: 'ריסק 5' },
        { value: '10', label: 'Risk Well' },
        { value: '15', label: 'ריסק 15' }
    ],
    2: [
        // Clal - כלל
        { value: '1', label: 'ריסק 1' },
        { value: '12', label: 'ריסק אישי' }
    ],
    3: [
        // Migdal - מגדל
        { value: '1', label: 'ריסק 1' },
        { value: '9', label: 'ריסק משולב' },
        { value: '16', label: 'ריסק מקס' }
    ],
    4: [
        // Harel - הראל
        { value: '1', label: 'ריסק 1' }
    ],
    5: [
        // Ayalon - איילון
        { value: '1', label: 'ריסק 1' }
    ],
    6: [
        // Menora - מנורה
        { value: '1', label: 'ריסק 1' },
        { value: '10', label: 'ריסק חבילה 533' },
        { value: '15', label: 'ריסק 15' },
        { value: '533', label: 'ריסק 10 חבילה 533' },
        { value: '557', label: 'ריסק 10 חבילה 557' }
    ],
    7: [
        // Hachshara - הכשרה
        { value: '1', label: 'ריסק 1' }
    ],
    22: [
        // IDI / Direct Insurance - איי.די.איי / ביטוח ישיר
        { value: '1', label: 'ריסק 1' }
    ]
};

// API result field mappings
export const RESULT_FIELDS = [
    {
        apiField: 'lifeInsuranceCost',
        label: { he: 'עלות חודשית', en: 'Monthly Cost' }
    },
    {
        apiField: 'totalCostForLifeInsuranceAmount',
        label: { he: 'סה"כ עלות', en: 'Total Cost' }
    },
    {
        apiField: 'releaseCost',
        label: { he: 'עלות שחרור', en: 'Waiver Cost' }
    },
    {
        apiField: 'maxLifeInsuranceAmount',
        label: { he: 'סכום מקסימלי', en: 'Max Amount' }
    },
    {
        apiField: 'hCoffRelatives',
        label: { he: 'מקדם שאירים', en: 'Relatives Coefficient' }
    },
    {
        apiField: 'planCodeText',
        label: { he: 'שם תוכנית', en: 'Plan Name' }
    }
];

// Risk Results View Fields - per 2Team API documentation
export const RISK_SUMMARY_FIELDS = [
    {
        newKey: 'lifeInsuranceCost',
        label: { he: 'עלות חודשית', en: 'Monthly Cost' }
    },
    {
        newKey: 'totalCostForLifeInsuranceAmount',
        label: { he: 'סה"כ עלות', en: 'Total Cost' }
    },
    {
        newKey: 'maxLifeInsuranceAmount',
        label: { he: 'סכום מקסימלי', en: 'Max Amount' }
    }
];

export const RISK_COVERAGE_FIELDS = [
    {
        type: 'section',
        label: { he: 'פירוט עלויות', en: 'Cost Breakdown' }
    },
    {
        newKey: 'releaseCost',
        label: { he: 'עלות שחרור', en: 'Waiver Cost' }
    }
];