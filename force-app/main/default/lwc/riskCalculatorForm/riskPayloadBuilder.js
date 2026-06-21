// Risk API Payload Builder
// Constructs the 2Team API payload for Risk calculations

import {
    API_POLICY_PRESET_ID,
    API_DEFAULT_RETIRE_AGE,
    API_MIN_RETIRE_AGE,
    API_MAX_RETIRE_AGE,
    API_DISCOUNT_COVER_ID,
    SF_FAMILY_STATE_SINGLE,
    SF_FAMILY_STATE_MARRIED,
    API_GENDER_MALE,
    API_GENDER_FEMALE,
    API_GENDER_UNSPECIFIED,
    SF_IS_RELEASE_YES
} from './riskConfig';

/**
 * Builds the Risk API payload from form data
 * @param {Object} formData - The form data object
 * @param {String} familyState - Marital status ('1' = single, '2' = married)
 * @returns {Object} - API-ready payload
 */
export function buildRiskPayload(formData, familyState) {
    const payload = {
        // Constants
        policyPresetId: API_POLICY_PRESET_ID,

        // Client Details
        birthDate: toISO8601(formData.BirthDate),
        gender: parseInt(formData.Gender, 10),
        isSmoking: convertToBoolean(formData.IsSmoking),

        // Policy Details
        producerID: parseInt(formData.ProducerID, 10),
        riskType: parseInt(formData.RiskType, 10),
        joinDate: toISO8601(formData.JoinDate),
        retireAge: parseInt(formData.RetireAge, 10) || API_DEFAULT_RETIRE_AGE,
        lifeInsuranceAmount: zeroFill(formData.LifeInsuranceAmount),
        isRelease: isReleaseFromPicklist(formData.IsRelease),

        // Supplements (percent → decimal: user enters 10, API expects 0.1)
        medicalSupplement: percentToDecimal(formData.MedicalSupplement),

        // Profession (must be string representation of profession ID, or empty string)
        profession: formData.Profession ? String(formData.Profession) : '',

        // Discounts Array
        discounts: buildDiscountsArray(formData.Discounts)
    };

    // Spouse Logic - Based on Marital Status (familyState)
    if (familyState === SF_FAMILY_STATE_SINGLE) {
        payload.spouseGender = API_GENDER_UNSPECIFIED;
    } else if (familyState === SF_FAMILY_STATE_MARRIED) {
        payload.spouseGender =
            genderIdentityToInt(formData.SpouseGender) ||
            API_GENDER_UNSPECIFIED;
    } else {
        // Default fallback for any other state
        payload.spouseGender = API_GENDER_UNSPECIFIED;
    }

    return payload;
}

/**
 * Convert a percentage value (e.g. 10) to its decimal equivalent (e.g. 0.1).
 * If the value is already in decimal form (< 1), it is passed through unchanged.
 * @param {*} val - Percentage value (e.g. 10 for 10%)
 * @returns {Number} - Decimal representation (e.g. 0.1), or 0 for empty/invalid
 */
function percentToDecimal(val) {
    if (val === null || val === undefined || val === '') return 0;
    const parsed = parseFloat(val);
    if (isNaN(parsed)) return 0;
    return parsed > 1 ? parsed / 100 : parsed;
}

/**
 * Zero-fill null/undefined/empty numeric values
 * @param {*} val - Value to check
 * @returns {Number} - 0 if null/undefined/empty, otherwise parsed number
 */
function zeroFill(val) {
    if (val === null || val === undefined || val === '') {
        return 0;
    }
    const parsed = parseFloat(val);
    return isNaN(parsed) ? 0 : parsed;
}

/**
 * Convert date string to ISO-8601 format
 * @param {String} dateStr - Date string (YYYY-MM-DD)
 * @returns {String|null} - ISO-8601 formatted string or null
 */
function toISO8601(dateStr) {
    if (!dateStr) {
        return null;
    }
    // Append time component for ISO-8601
    return `${dateStr}T00:00:00.000Z`;
}

// TODO: rearrage SF gender fields (duplicated with SF standard fields)
/**
 * Convert GenderIdentity string to API integer format
 * @param {String} genderIdentity - Gender string from SF (e.g., 'Male', 'Female')
 * @returns {Number|null} - 1 for Male, 2 for Female, null if not determinable
 */
function genderIdentityToInt(genderIdentity) {
    if (!genderIdentity) return null;
    const lower = genderIdentity.toString().toLowerCase();
    // Check Female FIRST because "female" contains "male"
    if (lower.includes('female')) return API_GENDER_FEMALE;
    if (lower.includes('male')) return API_GENDER_MALE;
    // Also handle numeric string values
    if (
        genderIdentity === String(API_GENDER_MALE) ||
        genderIdentity === API_GENDER_MALE
    )
        return API_GENDER_MALE;
    if (
        genderIdentity === String(API_GENDER_FEMALE) ||
        genderIdentity === API_GENDER_FEMALE
    )
        return API_GENDER_FEMALE;
    return null;
}

// TODO: change the SF field API and Value to be in English so handling wont be needed
/**
 * Convert Coverage_Waiver picklist to boolean for API
 *
 * BUSINESS LOGIC:
 * Premium Waiver (פטור מתשלום פרמיה) indicates whether the policy includes
 * a waiver of premium benefit in case of disability.
 *
 * DATA FLOW:
 * 1. Apex returns raw SF picklist: 'יש' (Yes), 'אין' (No), 'לא רלוונטי' (N/A)
 * 2. riskCalculatorForm.js converts 'יש' → true (boolean) for checkbox display
 * 3. This function receives either:
 *    - Raw string from SF on initial load: 'יש', 'אין', etc.
 *    - Boolean from form after user interaction: true/false
 * 4. API expects: boolean (true/false)
 *
 * @param {String|Boolean} picklistValue - Picklist value from SF ('יש', 'אין', 'לא רלוונטי') or boolean from form
 * @returns {Boolean} - true if 'יש' or true, false otherwise
 */
function isReleaseFromPicklist(picklistValue) {
    // Handle boolean values that may come from the form after user interaction
    if (typeof picklistValue === 'boolean') {
        return picklistValue;
    }
    // Handle raw SF picklist values: 'יש' (Yes) = true, anything else = false
    // 'אין' (No) and 'לא רלוונטי' (N/A) both map to false
    return picklistValue === SF_IS_RELEASE_YES;
}

/**
 * Convert various truthy values to boolean
 * @param {*} val - Value to convert
 * @returns {Boolean} - true/false
 */
function convertToBoolean(val) {
    if (typeof val === 'boolean') {
        return val;
    }
    if (typeof val === 'string') {
        return val === 'true' || val === '1';
    }
    if (typeof val === 'number') {
        return val === 1;
    }
    return false;
}

/**
 * Build discounts array with proper structure
 * @param {Array} discounts - Raw discounts from form
 * @returns {Array} - API-ready discounts array
 */
function buildDiscountsArray(discounts) {
    if (!Array.isArray(discounts) || discounts.length === 0) {
        return [];
    }
    // TODO: check buisness logic for discounts + find from year and to year in SF
    return discounts
        .map((d) => {
            const normalizedPercentage = percentToDecimal(d.DiscountPercentage);

            return {
                coverId: API_DISCOUNT_COVER_ID,
                discountPercentage: normalizedPercentage,
                fromYear: parseInt(d.FromYear, 10) || 0,
                toYear: parseInt(d.ToYear, 10) || 0
            };
        })
        .filter((d) => d.discountPercentage > 0); // Remove empty discounts
}

/**
 * Validate Risk payload before sending
 * @param {Object} payload - The payload to validate
 * @param {Boolean} isHebrew - Whether to return Hebrew error messages
 * @returns {Object} - {isValid: boolean, errors: string[]}
 */
export function validateRiskPayload(payload, isHebrew = false) {
    const errors = [];

    // Error messages in both languages
    const messages = {
        producerRequired: isHebrew
            ? 'יצרן הוא שדה חובה'
            : 'Producer ID is required',
        riskTypeRequired: isHebrew
            ? 'סוג מוצר הוא שדה חובה'
            : 'Risk Type is required',
        birthDateRequired: isHebrew
            ? 'תאריך לידה הוא שדה חובה'
            : 'Birth Date is required',
        genderRequired: isHebrew ? 'מין הוא שדה חובה' : 'Gender is required',
        lifeInsuranceAmountRequired: isHebrew
            ? 'סכום ביטוח חיים חייב להיות גדול מ-0'
            : 'Life Insurance Amount must be greater than 0',
        retireAgeRange: isHebrew
            ? 'גיל פרישה חייב להיות בין 18 ל-120'
            : 'Retirement Age must be between 18 and 120',
        discountPercentageRange: isHebrew
            ? 'אחוז ההנחה חייב להיות בין 0 ל-1 (לדוגמה, 0.2 עבור 20%)'
            : 'Percentage must be between 0 and 1 (e.g., 0.2 for 20%)',
        discountToYearGreater: isHebrew
            ? 'שנת סיום חייבת להיות גדולה משנת התחלה'
            : 'To Year must be greater than From Year'
    };

    // Required fields
    if (!payload.producerID) {
        errors.push(messages.producerRequired);
    }
    if (!payload.riskType) {
        errors.push(messages.riskTypeRequired);
    }
    if (!payload.birthDate) {
        errors.push(messages.birthDateRequired);
    }
    if (!payload.gender) {
        errors.push(messages.genderRequired);
    }
    if (!payload.lifeInsuranceAmount || payload.lifeInsuranceAmount <= 0) {
        errors.push(messages.lifeInsuranceAmountRequired);
    }
    if (
        !payload.retireAge ||
        payload.retireAge < API_MIN_RETIRE_AGE ||
        payload.retireAge > API_MAX_RETIRE_AGE
    ) {
        errors.push(messages.retireAgeRange);
    }

    // Discounts validation
    if (payload.discounts && payload.discounts.length > 0) {
        payload.discounts.forEach((d, idx) => {
            const discountLabel = isHebrew
                ? `הנחה ${idx + 1}`
                : `Discount ${idx + 1}`;

            if (d.discountPercentage < 0 || d.discountPercentage > 1) {
                errors.push(
                    `${discountLabel}: ${messages.discountPercentageRange}`
                );
            }
            if (d.toYear <= d.fromYear) {
                errors.push(
                    `${discountLabel}: ${messages.discountToYearGreater}`
                );
            }
        });
    }

    return {
        isValid: errors.length === 0,
        errors
    };
}