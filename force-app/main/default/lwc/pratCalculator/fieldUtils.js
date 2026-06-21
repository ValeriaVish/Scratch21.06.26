/**
 * Field filtering utilities for Prat Calculator forms.
 *
 * Each form declares an allowlist of field names relevant to its policy type.
 * pickAllowedFields enforces that only those fields enter formData, preventing
 * fields from other policy types (e.g. pension WCF fields) from leaking in.
 *
 * This file is intentionally copied as a sibling into each form component folder
 * (same pattern as formChangeUtils.js) because LWC does not allow cross-bundle
 * sibling file imports.
 */

/**
 * Returns a new object containing only the keys listed in allowedFields.
 * Keys absent from source are omitted (no undefined padding).
 * Keys absent from allowedFields are silently dropped.
 *
 * @param {Object} source - Raw incoming data (e.g. from Apex getCalculationFormData)
 * @param {string[]} allowedFields - Allowlist of field names for this policy type
 * @returns {Object} Filtered copy
 */
export function pickAllowedFields(source, allowedFields) {
    if (!source || !allowedFields) return source;
    const result = {};
    for (const key of allowedFields) {
        if (key in source) {
            result[key] = source[key];
        }
    }
    return result;
}