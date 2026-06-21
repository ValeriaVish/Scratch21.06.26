/**
 * Prat Calculator Percentage Utilities
 *
 * Shared helpers for converting percentage fields between display scale (0-100)
 * and decimal scale (0-1) in Prat Calculator child forms (pension, risk, and
 * future policy types).
 *
 * Forms mark percentage fields with `isPercentage: true` in their field metadata.
 * These utilities read that flag so no hard-coded field lists are needed per form.
 */

/**
 * Converts percentage fields from decimal (Apex) to display scale (UI) in-place.
 * Call once in the policyData setter, after deep-copying formData and before
 * taking the existedPolicyFormData snapshot.
 *
 * @param {Object} formData   - The form data object to mutate
 * @param {Array|Object} fieldsMeta - Array of field descriptors, or object map (FORM_FIELDS style)
 */
export function applyPercentageDisplay(formData, fieldsMeta) {
    const fields = Array.isArray(fieldsMeta)
        ? fieldsMeta
        : Object.values(fieldsMeta);
    fields
        .filter((f) => f.isPercentage)
        .forEach((f) => {
            const val = formData[f.key];
            if (typeof val === 'number' && val !== 0) {
                // Math.round(...* 100) / 100 prevents floating-point drift
                // e.g. 0.0410 * 100 = 4.1 (not 4.100000000001)
                formData[f.key] = Math.round(val * 100 * 100) / 100;
            }
        });
}

/**
 * Returns a deep copy of formData with percentage fields converted back to
 * decimal scale (0-1) for the 2Team API and the Forms module.
 * Pure function — never mutates the original.
 *
 * @param {Object} formData   - The form data object (display scale, 0-100)
 * @param {Array|Object} fieldsMeta - Array of field descriptors, or object map (FORM_FIELDS style)
 * @returns {Object} New object with percentage fields divided by 100
 */
export function buildDecimalData(formData, fieldsMeta) {
    const data = JSON.parse(JSON.stringify(formData));
    const fields = Array.isArray(fieldsMeta)
        ? fieldsMeta
        : Object.values(fieldsMeta);
    fields
        .filter((f) => f.isPercentage)
        .forEach((f) => {
            if (typeof data[f.key] === 'number') {
                data[f.key] = data[f.key] / 100;
            }
        });
    return data;
}