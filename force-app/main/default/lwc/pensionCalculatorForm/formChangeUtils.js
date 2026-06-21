/**
 * Form change detection utilities for the Prat Calculator.
 *
 * These utilities implement field-level comparison with type normalization,
 * replacing the brittle JSON.stringify approach. Each form component keeps
 * a local copy of this file as a sibling import (`./formChangeUtils`).
 *
 * To track a new field: add its key to PENSION_TRACKED_KEYS or RISK_TRACKED_KEYS
 * in the respective form component. No changes needed here.
 *
 * computeChangedFieldsMap accepts ALL form field keys (not just tracked ones) and
 * is used to power per-field UI indicators (amber border, revert button, tooltip).
 */

/**
 * Normalizes a primitive value for comparison.
 * Treats null / undefined / '' as equivalent ("empty").
 * Booleans only recognized from explicit true/false/'true'/'false'.
 * Numeric strings coerced to numbers so '3' === 3.
 */
function normalizePrimitive(val) {
    if (val === null || val === undefined || val === '') return null;
    if (val === true || val === 'true') return true;
    if (val === false || val === 'false') return false;
    const num = Number(val);
    if (!isNaN(num) && val !== '' && val !== true && val !== false) return num;
    return String(val);
}

/**
 * Deep structural equality check with type normalization.
 * Handles primitives, arrays, and plain objects.
 * Arrays: compared element-by-element (order matters).
 * Objects: compared key-by-key over the union of both key sets.
 */
function normalizedEqual(a, b) {
    // Both arrays
    if (Array.isArray(a) && Array.isArray(b)) {
        if (a.length !== b.length) return false;
        return a.every((item, i) => normalizedEqual(item, b[i]));
    }
    // One array, one not
    if (Array.isArray(a) !== Array.isArray(b)) return false;

    // Both plain objects (non-null, non-array)
    if (a && b && typeof a === 'object' && typeof b === 'object') {
        const keysA = Object.keys(a);
        const keysB = Object.keys(b);
        const allKeys = new Set([...keysA, ...keysB]);
        for (const key of allKeys) {
            if (!normalizedEqual(a[key], b[key])) return false;
        }
        return true;
    }

    // Primitives — normalize before comparing
    return normalizePrimitive(a) === normalizePrimitive(b);
}

/**
 * Compares current form fields against original for a specific set of tracked keys.
 *
 * @param {Object} current - Current formData object
 * @param {Object} original - Original (baseline) formData object
 * @param {string[]} trackedKeys - Explicit opt-in list of field keys to compare
 * @returns {{ hasChanges: boolean, changedKeys: string[] }}
 */
function computeFormChanges(current, original, trackedKeys) {
    if (!current || !original || !trackedKeys || trackedKeys.length === 0) {
        return { hasChanges: false, changedKeys: [] };
    }

    const changedKeys = trackedKeys.filter(
        (key) => !normalizedEqual(current[key], original[key])
    );

    return {
        hasChanges: changedKeys.length > 0,
        changedKeys
    };
}

/**
 * Compares current investment route percentages against the original snapshot.
 * Each route entry has { tagmulim, pizuim, directExpenses }.
 *
 * @param {Object} current - Current routePercentages map keyed by track value
 * @param {Object} original - Original _existedRoutePercentages snapshot
 * @returns {{ hasChanges: boolean }}
 */
function computeRouteChanges(current, original) {
    if (!current || !original) return { hasChanges: false };

    const allKeys = new Set([
        ...Object.keys(current),
        ...Object.keys(original)
    ]);

    for (const key of allKeys) {
        if (!normalizedEqual(current[key], original[key])) {
            return { hasChanges: true };
        }
    }

    return { hasChanges: false };
}

/**
 * Builds a map of every field key that differs from its baseline value,
 * pointing to the original (baseline) value for that key.
 *
 * Unlike computeFormChanges, this function accepts ALL field keys — not just
 * the opt-in tracked set — so the full form can show per-field UI indicators.
 *
 * @param {Object} current - Current formData object
 * @param {Object} original - Original (baseline) formData object
 * @param {string[]} allKeys - All form field keys to inspect
 * @returns {Map<string, *>} Map from changed key → original value
 */
function computeChangedFieldsMap(current, original, allKeys) {
    const map = new Map();
    if (!current || !original || !allKeys) return map;
    for (const key of allKeys) {
        if (!normalizedEqual(current[key], original[key])) {
            map.set(key, original[key]);
        }
    }
    return map;
}

export {
    normalizedEqual,
    computeFormChanges,
    computeRouteChanges,
    computeChangedFieldsMap
};