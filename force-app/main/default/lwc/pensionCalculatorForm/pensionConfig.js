// Pension Calculator Configuration
// Defines pension fund metadata, assembles route data from dedicated config files,
// and provides results view field configs.
//
// Each fund is keyed by its unique KerenNo string.
// The 'vat' field is included for informational context only.

import { INSURANCE_ROUTES_DATA } from './pensionInsuranceRoutesConfig';
import { INVESTMENT_TRACKS_DATA } from './pensionInvestmentRoutesConfig';

// Maps directly to Life_Policy__c.Fund_Type__c picklist API values.
export const PENSION_FUND_CATEGORY = {
    COMPREHENSIVE: '2', // מקיפה
    GENERAL: '3' // כללית / משלימה / פלוס
};

export const PENSION_FUND_DATA = {
    1328: {
        label: 'אלטשולר שחם פנסיה מקיפה',
        vat: '513173393',
        kerenNo: '1328',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['1328'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['1328']
    },
    1329: {
        label: 'אלטשולר שחם פנסיה כללית',
        vat: '513173393',
        kerenNo: '1329',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['1329'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['1329']
    },
    163: {
        label: 'איילון מיטב פנסיה מקיפה',
        vat: '512065202',
        kerenNo: '163',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['163'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['163']
    },
    660: {
        label: 'איילון מיטב פנסיה כללית',
        vat: '512065202',
        kerenNo: '660',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['660'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['660']
    },
    209: {
        label: 'הפניקס פנסיה מקיפה',
        vat: '513026484',
        kerenNo: '209',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['209'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['209']
    },
    671: {
        label: 'הפניקס פנסיה כללית',
        vat: '513026484',
        kerenNo: '671',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['671'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['671']
    },
    214: {
        label: 'הראל פנסיה',
        vat: '512267592',
        kerenNo: '214',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['214'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['214']
    },
    662: {
        label: 'הראל פנסיה כללית',
        vat: '512267592',
        kerenNo: '662',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['662'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['662']
    },
    170: {
        label: 'כלל פנסיה מקיפה',
        vat: '512244146',
        kerenNo: '170',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['170'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['170']
    },
    667: {
        label: 'כלל פנסיה משלימה',
        vat: '512244146',
        kerenNo: '667',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['667'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['667']
    },
    162: {
        label: 'מגדל מקפת אישית',
        vat: '512237744',
        kerenNo: '162',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['162'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['162']
    },
    659: {
        label: 'מגדל מקפת משלימה',
        vat: '512237744',
        kerenNo: '659',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['659'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['659']
    },
    168: {
        label: 'מבטחים חדשה',
        vat: '512245812',
        kerenNo: '168',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['168'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['168']
    },
    665: {
        label: 'מבטחים החדשה "פלוס"',
        vat: '512245812',
        kerenNo: '665',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['665'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['665']
    },
    14036: {
        label: 'אינפיניטי קרן פנסיה מקיפה',
        vat: '513621110',
        kerenNo: '14036',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['14036'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['14036']
    },
    14044: {
        label: 'אינפיניטי קרן פנסיה כללית',
        vat: '513621110',
        kerenNo: '14044',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['14044'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['14044']
    },
    13908: {
        label: 'מור קרן פנסיה מקיפה',
        vat: '514956465',
        kerenNo: '13908',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        insuranceRoutes: INSURANCE_ROUTES_DATA['13908'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['13908']
    },
    13918: {
        label: 'מור קרן פנסיה כללית',
        vat: '514956465',
        kerenNo: '13918',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        insuranceRoutes: INSURANCE_ROUTES_DATA['13918'],
        investmentRoutes: INVESTMENT_TRACKS_DATA['13918']
    }
};

// Flat list of funds for the KerenNo combobox dropdown.
// Each entry mirrors the vat from PENSION_FUND_DATA so filter functions
// can match by producer without a second lookup.
export const PENSION_FUND_OPTIONS = [
    {
        label: 'אלטשולר שחם פנסיה מקיפה (1328)',
        value: '1328',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '513173393'
    },
    {
        label: 'אלטשולר שחם פנסיה כללית (1329)',
        value: '1329',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '513173393'
    },
    {
        label: 'איילון מיטב פנסיה מקיפה (163)',
        value: '163',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '512065202'
    },
    {
        label: 'איילון מיטב פנסיה כללית (660)',
        value: '660',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '512065202'
    },
    {
        label: 'הפניקס פנסיה מקיפה (209)',
        value: '209',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '513026484'
    },
    {
        label: 'הפניקס פנסיה כללית (671)',
        value: '671',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '513026484'
    },
    {
        label: 'הראל פנסיה (214)',
        value: '214',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '512267592'
    },
    {
        label: 'הראל פנסיה כללית (662)',
        value: '662',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '512267592'
    },
    {
        label: 'כלל פנסיה מקיפה (170)',
        value: '170',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '512244146'
    },
    {
        label: 'כלל פנסיה משלימה (667)',
        value: '667',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '512244146'
    },
    {
        label: 'מגדל מקפת אישית (162)',
        value: '162',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '512237744'
    },
    {
        label: 'מגדל מקפת משלימה (659)',
        value: '659',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '512237744'
    },
    {
        label: 'מבטחים חדשה (168)',
        value: '168',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '512245812'
    },
    {
        label: 'מבטחים החדשה "פלוס" (665)',
        value: '665',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '512245812'
    },
    {
        label: 'אינפיניטי קרן פנסיה מקיפה (14036)',
        value: '14036',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '513621110'
    },
    {
        label: 'אינפיניטי קרן פנסיה כללית (14044)',
        value: '14044',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '513621110'
    },
    {
        label: 'מור קרן פנסיה מקיפה (13908)',
        value: '13908',
        fundCategory: PENSION_FUND_CATEGORY.COMPREHENSIVE,
        vat: '514956465'
    },
    {
        label: 'מור קרן פנסיה כללית (13918)',
        value: '13918',
        fundCategory: PENSION_FUND_CATEGORY.GENERAL,
        vat: '514956465'
    }
];

/**
 * Returns the PENSION_FUND_DATA key for a given KerenNo.
 *
 * Currently the key is always the KerenNo string itself, since every fund
 * has a unique KerenNo in the source data.
 *
 * This function exists as a single place to add disambiguation if a future
 * data update introduces two funds sharing the same KerenNo — fix it here
 * and all callers are automatically corrected.
 *
 * Example — if KerenNo 671 were ever shared by two funds (הפניקס and הראל),
 * disambiguation would look like:
 *   if (kerenNo === '671' && vat === '512267592') return '214'; // הראל
 *   return String(kerenNo);
 *
 * @param {string} kerenNo - pension fund number (e.g. '671', '214')
 * @returns {string} key into PENSION_FUND_DATA
 */
export function getPensionFundKey(kerenNo) {
    return String(kerenNo);
}

// Pension Results View Configuration
// Defines how API response fields map to Salesforce policy fields for results display

const PENSION_SUMMARY_FIELDS = [
    {
        newKey: 'retireBalance',
        existingKey: 'ProFin__Total_Accumulation__c',
        label: { he: 'חיסכון צפוי', en: 'Expected Savings' }
    },
    {
        newKey: 'pensionForZikna',
        existingKey: 'ProFin__Old_Age_Pension_Amount__c',
        label: { he: 'קצבה חודשית', en: 'Monthly Allowance' }
    },
    {
        newKey: 'hCoff',
        existingKey: 'ProFin__Guaranteed_Retirement_Age_Coefficient__c',
        label: { he: 'מקדם לחישוב', en: 'Calculation Factor' }
    }
];

const PENSION_COVERAGE_FIELDS = [
    {
        type: 'section',
        label: {
            he: 'כיסויים ביטוחיים לפגיעה ראשונה',
            en: 'First Injury Insurance Coverages'
        }
    },
    {
        newKey: 'pensionForZikna',
        existingKey: 'ProFin__Old_Age_Pension_Amount__c',
        label: { he: 'זקנה', en: 'Old Age' }
    },
    {
        newKey: 'pensionForDisability',
        existingKey: 'ProFin__Disability_Pension_Amount_Cur__c',
        label: { he: 'נכות (סכום ביטוח)', en: 'Disability (Insurance Amount)' }
    },
    {
        newKey: 'costForDisability',
        existingKey: 'ProFin__The_Cost_of_Disability_Coverage_Cur__c',
        label: { he: 'נכות (מחיר)', en: 'Disability (Costs)' }
    },
    {
        newKey: 'pensionForRelatives',
        existingKey: 'ProFin__Dependent_Parent_Survivor_Pension_Cur__c',
        label: { he: 'שארים (סכום ביטוח)', en: 'Survivors (Insurance Amount)' }
    },
    {
        newKey: 'costForRelatives',
        existingKey: 'ProFin__Disabled_Survivor_Pension_Coverage_Cost__c',
        label: { he: 'שארים (מחיר)', en: 'Survivors (Costs)' }
    },
    {
        newKey: 'pensionForDisabilityNursing',
        existingKey: 'ProFin__Disability_Pension_Amount_Cur__c',
        label: {
            he: 'נכה סיעודי (סכום ביטוח)',
            en: 'Nursing Disability (Insurance Amount)'
        }
    },
    {
        newKey: 'pensionForOrphan',
        existingKey: 'ProFin__Orphan_s_Survivor_Pension_Insur_Plan_Cur__c',
        label: { he: 'יתום (סכום ביטוח)', en: 'Orphan (Insurance Amount)' }
    },
    {
        newKey: 'pensionForAlmana',
        existingKey: 'ProFin__Widow_Widower_Survivor_Pension_Cur__c',
        label: { he: 'אלמן (סכום ביטוח)', en: 'Widower (Insurance Amount)' }
    }
];

/**
 * Returns the subset of PENSION_FUND_OPTIONS that matches the given fund category.
 *
 * @param {string} fundType - Raw Life_Policy__c.Fund_Type__c API value ('2' or '3').
 *   Use PENSION_FUND_CATEGORY constants for clarity:
 *     PENSION_FUND_CATEGORY.COMPREHENSIVE ('2') — מקיפה
 *     PENSION_FUND_CATEGORY.GENERAL        ('3') — כללית / משלימה / פלוס
 *
 * Unrecognised values (null, undefined, '1'/Basic) return all funds.
 *
 * @returns {Array<{label: string, value: string, fundCategory: string}>}
 */
export function getPensionFundOptionsByType(fundType) {
    const category = String(fundType || '');
    if (!category || !Object.values(PENSION_FUND_CATEGORY).includes(category)) {
        return [...PENSION_FUND_OPTIONS];
    }
    return PENSION_FUND_OPTIONS.filter((opt) => opt.fundCategory === category);
}

/**
 * Returns PENSION_FUND_OPTIONS filtered by both producer VAT and fund category.
 * Each dimension is optional — passing null/empty skips that filter.
 *
 * @param {string|null} producerVat - Carrier Vat_Number__c value (e.g. '513173393')
 * @param {string|null} fundType    - Life_Policy__c.Fund_Type__c ('2' = מקיפה, '3' = כללית)
 * @returns {Array<{label: string, value: string, fundCategory: string, vat: string}>}
 */
export function getPensionFundOptionsByFilters(producerVat, fundType) {
    const vatFilter = String(producerVat || '').trim();
    const category = String(fundType || '').trim();
    const validCategories = Object.values(PENSION_FUND_CATEGORY);

    return PENSION_FUND_OPTIONS.filter((opt) => {
        const vatMatch = !vatFilter || opt.vat === vatFilter;
        const categoryMatch =
            !category ||
            !validCategories.includes(category) ||
            opt.fundCategory === category;
        return vatMatch && categoryMatch;
    });
}

export { PENSION_SUMMARY_FIELDS, PENSION_COVERAGE_FIELDS };