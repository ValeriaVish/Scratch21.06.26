import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import {
    FORM_FIELDS,
    SECTIONS,
    PRODUCER_RISK_MAP,
    API_DEFAULT_RETIRE_AGE,
    SF_FAMILY_STATE_MARRIED,
    SF_IS_RELEASE_YES
} from './riskConfig';
import { buildRiskPayload, validateRiskPayload } from './riskPayloadBuilder';
import {
    computeFormChanges,
    computeChangedFieldsMap,
    normalizedEqual
} from './formChangeUtils';
import {
    applyPercentageDisplay,
    buildDecimalData
} from 'c/pratCalculatorPercentageUtils';

/**
 * Opt-in list of form field keys that affect the policy operation type for the
 * Forms module. Insured-details fields (Gender, BirthDate, FamilyState,
 * RetireAge) and UI-only fields (policyId, actionType) are
 * intentionally excluded.
 *
 * To track an additional field: append its key here.
 */
const RISK_TRACKED_KEYS = [
    'ProducerID',
    'RiskType',
    'Profession',
    'JoinDate',
    'LifeInsuranceAmount',
    'IsSmoking',
    'IsRelease',
    'MedicalSupplement',
    'Discounts'
];

/**
 * Formats an original (baseline) field value into a human-readable string
 * for display in the per-field change tooltip.
 *
 * @param {*} value - The original value from existedPolicyFormData
 * @param {Object} field - The field metadata object (key, type, options, etc.)
 * @param {boolean} isHebrew - Whether the UI language is Hebrew
 * @returns {string}
 */
function formatOriginalValue(value, field, isHebrew) {
    if (value === null || value === undefined || value === '') {
        return isHebrew ? '(ריק)' : '(empty)';
    }

    if (field.isCombobox) {
        const optionSets = [field.options, field.allOptions].filter(
            Array.isArray
        );
        for (const opts of optionSets) {
            const match = opts.find((o) => String(o.value) === String(value));
            if (match) return match.label;
        }
        return String(value);
    }
    if (field.isCheckbox) {
        return value === true || value === 'true'
            ? isHebrew
                ? 'כן'
                : 'Yes'
            : isHebrew
              ? 'לא'
              : 'No';
    }
    if (field.isDate) {
        try {
            return new Date(value).toLocaleDateString(
                isHebrew ? 'he-IL' : 'en-US'
            );
        } catch {
            return String(value);
        }
    }
    if (field.isNumber) {
        const num = Number(value);
        return isNaN(num) ? String(value) : num.toLocaleString();
    }
    return String(value);
}

export default class RiskCalculatorForm extends LightningElement {
    // @api properties passed from parent
    _policyData;
    @api
    get policyData() {
        return this._policyData;
    }
    set policyData(value) {
        this._policyData = value;
        if (value && Object.keys(value).length > 0) {
            this.formData = this.normalizeFormData(
                JSON.parse(JSON.stringify(value))
            );
            this.existedPolicyFormData = JSON.parse(
                JSON.stringify(this.formData)
            );

            if (value.ProducerID && this.carrierProducerMap) {
                this.selectedProducer =
                    this.carrierProducerMap[value.ProducerID];
                if (this.selectedProducer) {
                    this.updateFilteredRiskTypes();
                }
            }
        }
    }

    normalizeFormData(data) {
        // Apply field-level defaults for missing/empty values
        Object.values(FORM_FIELDS).forEach((field) => {
            const val = data[field.key];
            const isEmpty = val === null || val === undefined || val === '';
            if (isEmpty && field.defaultValue !== undefined) {
                data[field.key] = field.defaultValue;
            }
        });

        // Coerce boolean fields — SF can send true/false, 1/0, 'true'/'false'
        const toBoolean = (val) =>
            val === true || val === 'true' || val === 1 || val === '1';
        data.IsSmoking = toBoolean(data.IsSmoking);
        // TODO: change the SF picklist value for IsRelease to English ('יש' → 'true')
        data.IsRelease =
            toBoolean(data.IsRelease) || data.IsRelease === SF_IS_RELEASE_YES;

        // Seed Discounts from flat DiscountPercentage field when no rows exist
        if (
            data.DiscountPercentage &&
            (!data.Discounts || data.Discounts.length === 0)
        ) {
            data.Discounts = [
                {
                    DiscountPercentage: data.DiscountPercentage,
                    FromYear: 0,
                    ToYear: 0
                }
            ];
        }
        data.Discounts = data.Discounts || [];

        // Convert FORM_FIELDS percentage fields from decimal (Apex) to display scale (UI)
        applyPercentageDisplay(data, Object.values(FORM_FIELDS));

        // Convert Discount percentages from decimal to display scale when coming from Apex
        if (Array.isArray(data.Discounts)) {
            data.Discounts.forEach((d) => {
                const val = parseFloat(d.DiscountPercentage);
                if (!isNaN(val) && val !== 0 && val <= 1) {
                    d.DiscountPercentage = Math.round(val * 100 * 100) / 100;
                }
            });
        }

        return data;
    }

    _carriersOptions = [];
    @api
    get carriersOptions() {
        return this._carriersOptions;
    }
    set carriersOptions(value) {
        // Filter carriers to only show those that offer Risk insurance products
        // Only carriers with Producer IDs defined in PRODUCER_RISK_MAP support Risk policies
        const riskProducerIds = Object.keys(PRODUCER_RISK_MAP);

        // Step 1: Filter to Risk carriers only
        // TODO: ProFin__Fund_Number__c is deprecated. Replaced by ProducerID_2TEAM__c
        const riskCarriers = (value || []).filter((carrier) => {
            const producerId = carrier.ProFin__ProducerID_2TEAM__c;
            return riskProducerIds.includes(String(producerId));
        });

        // Step 2: Deduplicate by Producer ID (keep first occurrence of each Producer ID)
        const seenProducerIds = new Set();
        this._carriersOptions = riskCarriers.filter((carrier) => {
            const producerId = carrier.ProFin__ProducerID_2TEAM__c;
            if (seenProducerIds.has(producerId)) {
                return false; // Skip duplicates
            }
            seenProducerIds.add(producerId);
            return true; // Keep first occurrence
        });
    }

    _carrierProducerMap = {};
    @api
    get carrierProducerMap() {
        return this._carrierProducerMap;
    }
    set carrierProducerMap(value) {
        this._carrierProducerMap = value || {};

        // If policyData already arrived with a ProducerID, set selectedProducer now
        if (this.formData?.ProducerID && this._carrierProducerMap) {
            this.selectedProducer =
                this._carrierProducerMap[this.formData.ProducerID];
            if (this.selectedProducer) {
                this.updateFilteredRiskTypes();
            }
        }
    }

    _genderOptions = [];
    @api
    get genderOptions() {
        return this._genderOptions;
    }
    set genderOptions(value) {
        this._genderOptions = value;
    }

    _maritalStatusOptions = [];
    @api
    get maritalStatusOptions() {
        return this._maritalStatusOptions;
    }
    set maritalStatusOptions(value) {
        this._maritalStatusOptions = value;
    }

    @api isHebrew;
    @api actionType;

    // Internal state
    @track formData = {};
    @track existedPolicyFormData = {};
    @track filteredRiskTypes = [];
    @track selectedProducer;

    connectedCallback() {
        // Initialize formData with safe defaults
        if (!this.formData || Object.keys(this.formData).length === 0) {
            this.initializeEmptyForm();
        }

        // Initialize discounts if not present
        if (!this.formData.Discounts) {
            this.formData.Discounts = [];
        }
    }

    get isHebrewUI() {
        return this.isHebrew !== false; // Default to true if not specified
    }

    initializeEmptyForm() {
        this.formData = {
            policyId: '',
            policyNumber: '',
            actionType: this.actionType || '',
            ProducerID: '',
            RiskType: '',
            Gender: '',
            BirthDate: '',
            IsSmoking: false,
            FamilyState: '',
            JoinDate: '',
            RetireAge: API_DEFAULT_RETIRE_AGE,
            LifeInsuranceAmount: '',
            IsRelease: false,
            MedicalSupplement: 0,
            Discounts: []
        };
        this.existedPolicyFormData = JSON.parse(JSON.stringify(this.formData));
    }

    get changedFieldsMap() {
        if (this.actionType === 'add') return new Map();
        const allKeys = Object.values(FORM_FIELDS).map((f) => f.key);
        return computeChangedFieldsMap(
            this.formData,
            this.existedPolicyFormData,
            allKeys
        );
    }

    get discountsChanged() {
        if (this.actionType === 'add') return false;
        if (!this.existedPolicyFormData || !this.formData) return false;
        return !normalizedEqual(
            this.formData.Discounts,
            this.existedPolicyFormData.Discounts
        );
    }

    get discountsOriginalSummary() {
        if (!this.existedPolicyFormData?.Discounts) return '';
        const orig = this.existedPolicyFormData.Discounts;
        if (!orig || orig.length === 0) {
            return this.isHebrewUI ? '(ריק)' : '(empty)';
        }
        return `${orig.length} ${this.isHebrewUI ? 'הנחות' : 'discounts'}`;
    }

    // Getters for form rendering
    get formFieldsMeta() {
        const changed = this.changedFieldsMap;
        return Object.values(FORM_FIELDS).map((field) => {
            let fieldValue = this.formData[field.key];

            // For checkbox fields, ensure boolean conversion
            if (field.type === 'checkbox') {
                fieldValue =
                    fieldValue === true ||
                    fieldValue === 'true' ||
                    fieldValue === 1 ||
                    fieldValue === '1';
            }

            const isCombobox = field.type === 'combobox';
            const isCheckbox = field.type === 'checkbox';
            const isDate = field.type === 'date';
            const isNumber = field.type === 'number';

            // Resolve the options for this combobox field so formatOriginalValue can look up labels
            let resolvedOptions = [];
            if (isCombobox) {
                if (field.key === 'ProducerID')
                    resolvedOptions = this._carriersOptions;
                else if (field.key === 'RiskType')
                    resolvedOptions = this.filteredRiskTypes;
                else if (field.key === 'Gender')
                    resolvedOptions = this._genderOptions;
                else if (field.key === 'FamilyState')
                    resolvedOptions = this._maritalStatusOptions;
            }

            let resolvedAllOptions;
            if (isCombobox && field.key === 'RiskType') {
                const origProducerId = this.existedPolicyFormData?.ProducerID;
                const orig2TeamId = origProducerId
                    ? this._carrierProducerMap?.[origProducerId]
                    : undefined;
                resolvedAllOptions = orig2TeamId
                    ? PRODUCER_RISK_MAP[parseInt(orig2TeamId, 10)]
                    : undefined;
            }

            const isChanged = changed.has(field.key);
            const fieldMeta = {
                isCombobox,
                isCheckbox,
                isDate,
                isNumber,
                options: resolvedOptions,
                allOptions: resolvedAllOptions
            };
            const originalDisplayValue = isChanged
                ? formatOriginalValue(
                      changed.get(field.key),
                      fieldMeta,
                      this.isHebrewUI
                  )
                : '';

            return {
                ...field,
                label: this.isHebrewUI ? field.label.he : field.label.en,
                value: fieldValue,
                isCombobox,
                isProducerID: field.key === 'ProducerID',
                isRiskType: field.key === 'RiskType',
                isGender: field.key === 'Gender',
                isFamilyState: field.key === 'FamilyState',
                isProfessionSearch: field.type === 'profession-search',
                isDate,
                isNumber,
                isCheckbox,
                isChanged,
                originalDisplayValue,
                wrapperClass: isChanged
                    ? 'field-wrapper field-changed'
                    : 'field-wrapper',
                colClass: field.fullWidth
                    ? 'slds-col slds-size_1-of-1'
                    : 'slds-col slds-size_1-of-1 slds-medium-size_1-of-2'
            };
        });
    }

    get sections() {
        const fieldsBySection = {};

        // Group fields by section
        this.formFieldsMeta.forEach((field) => {
            if (!fieldsBySection[field.section]) {
                fieldsBySection[field.section] = [];
            }
            fieldsBySection[field.section].push(field);
        });

        // Build sections with their fields
        return SECTIONS.map((section) => ({
            ...section,
            label: this.isHebrewUI ? section.label.he : section.label.en,
            fields: (fieldsBySection[section.id] || []).sort(
                (a, b) => a.order - b.order
            ),
            // Hide spouse section if not married
            isVisible:
                section.conditional && section.id === 'spouse'
                    ? this.showSpouseSection
                    : true
        })).filter((sec) => sec.isVisible && sec.fields.length > 0);
    }

    get showSpouseSection() {
        return String(this.formData?.FamilyState) === SF_FAMILY_STATE_MARRIED;
    }

    get discountsWithKeys() {
        return (this.formData.Discounts || []).map((discount, index) => ({
            ...discount,
            key: discount.Id || `discount_${index}`
        }));
    }

    get discountLabels() {
        return {
            title: this.isHebrewUI ? 'הנחות' : 'Discounts',
            percentage: this.isHebrewUI
                ? 'אחוז הנחה (%)'
                : 'Discount Percentage (%)',
            fromYear: this.isHebrewUI ? 'משנה' : 'From Year',
            toYear: this.isHebrewUI ? 'עד שנה' : 'To Year',
            add: this.isHebrewUI ? 'הוסף הנחה' : 'Add Discount',
            remove: this.isHebrewUI ? 'הסר' : 'Remove'
        };
    }

    get isNextDisabled() {
        return !this.actionType;
    }

    get cancelLabel() {
        return this.isHebrewUI ? 'ביטול' : 'Cancel';
    }

    get nextLabel() {
        return this.isHebrewUI ? 'הבא' : 'Next';
    }

    get isRiskTypeDisabled() {
        return !this.selectedProducer;
    }

    // Event handlers
    handleInputChange(event) {
        const { name, type, value, checked } = event.target;
        const finalValue = type === 'checkbox' ? checked : value;

        if (name === 'ProducerID') {
            // User selected a carrier (value is Salesforce Account ID)
            // Look up the Fund Number for filtering Risk Types
            const selectedCarrier = this._carriersOptions.find(
                (c) => c.value === value
            );
            // TODO: ProFin__Fund_Number__c is deprecated. Replaced by ProducerID_2TEAM__c
            const numericProducerID =
                selectedCarrier?.ProFin__ProducerID_2TEAM__c;

            console.log('Producer changed:', {
                salesforceId: value,
                numericProducerID: numericProducerID,
                carrier: selectedCarrier
            });

            // Store Account ID in formData (for combobox display)
            this.formData.ProducerID = value;
            // Store Fund Number for filtering
            this.selectedProducer = numericProducerID;
            this.formData.RiskType = ''; // Reset risk type when producer changes
            this.formData.Profession = ''; // Reset profession when producer changes
            this.updateFilteredRiskTypes();
            this.dispatchChangeEvent();
            return;
        }

        if (name === 'FamilyState') {
            this.formData.FamilyState = finalValue;
            // Note: Spouse data is kept in formData but hidden/not sent when single
            // This allows users to switch back and forth without losing data
            this.dispatchChangeEvent();
            return;
        }

        this.formData = {
            ...this.formData,
            [name]: finalValue
        };
        this.dispatchChangeEvent();
    }

    updateFilteredRiskTypes() {
        const producerId = parseInt(this.selectedProducer, 10);
        this.filteredRiskTypes = PRODUCER_RISK_MAP[producerId] || [];
    }

    // Discount management
    addDiscount() {
        const discounts = [...(this.formData.Discounts || [])];
        discounts.push({
            DiscountPercentage: 0,
            FromYear: 0,
            ToYear: 0
        });
        this.formData.Discounts = discounts;
        this.dispatchChangeEvent();
    }

    removeDiscount(event) {
        const idx = Number(event.target.dataset.index);
        const discounts = [...(this.formData.Discounts || [])];
        discounts.splice(idx, 1);
        this.formData.Discounts = discounts;
        this.dispatchChangeEvent();
    }

    handleDiscountChange(event) {
        const { index, field } = event.target.dataset;
        const value = event.target.value;

        const discounts = [...(this.formData.Discounts || [])];
        discounts[Number(index)][field] = value;
        this.formData.Discounts = discounts;
        this.dispatchChangeEvent();
    }

    handleProfessionSelected(event) {
        const { professionId, professionDescription } = event.detail;
        console.log('Profession selected:', {
            professionId,
            professionDescription
        });

        this.formData.Profession = professionId;
        this.dispatchChangeEvent();
    }

    // Public methods
    @api
    getFormData() {
        return this.formData;
    }

    @api
    hasChanges() {
        if (this.actionType === 'add') return false;
        return computeFormChanges(
            this.formData,
            this.existedPolicyFormData,
            RISK_TRACKED_KEYS
        ).hasChanges;
    }

    get detectedChangeType() {
        if (this.actionType === 'add') return null;
        if (!this.existedPolicyFormData || !this.formData) return null;
        if (
            this.formData.ProducerID !== this.existedPolicyFormData.ProducerID
        ) {
            return 'TRANSFER';
        }
        const { hasChanges } = computeFormChanges(
            this.formData,
            this.existedPolicyFormData,
            RISK_TRACKED_KEYS
        );
        return hasChanges ? 'CHANGE' : null;
    }

    @api
    validate() {
        const errors = [];
        const form = this.formData;

        // Check required fields from config
        Object.values(FORM_FIELDS).forEach((fieldMeta) => {
            if (!fieldMeta.required) return;

            const key = fieldMeta.key;
            const val = form[key];
            const fieldLabel = this.isHebrewUI
                ? fieldMeta.label.he
                : fieldMeta.label.en;

            // Check if field should be shown based on conditions
            if (fieldMeta.showWhen) {
                const conditionField = fieldMeta.showWhen.field;
                const conditionValue = fieldMeta.showWhen.value;
                if (form[conditionField] !== conditionValue) {
                    return; // Skip validation if field is hidden
                }
            }

            const isMissing =
                val === null ||
                val === undefined ||
                (typeof val === 'string' && val.trim() === '');

            if (isMissing) {
                errors.push(
                    `${fieldLabel} ${this.isHebrewUI ? 'חובה' : 'is required'}`
                );
            }
        });

        // Validate discounts
        if (this.formData.Discounts && this.formData.Discounts.length > 0) {
            this.formData.Discounts.forEach((discount, idx) => {
                const dp = parseFloat(discount.DiscountPercentage);
                const fy = parseInt(discount.FromYear, 10);
                const ty = parseInt(discount.ToYear, 10);

                if (dp < 0 || dp > 100) {
                    errors.push(
                        `${this.isHebrewUI ? 'הנחה' : 'Discount'} ${idx + 1}: ${this.isHebrewUI ? 'אחוז ההנחה חייב להיות בין 0 ל-100' : 'Percentage must be between 0 and 100'}`
                    );
                }
                if (ty <= fy) {
                    errors.push(
                        `${this.isHebrewUI ? 'הנחה' : 'Discount'} ${idx + 1}: ${this.isHebrewUI ? 'שנת סיום חייבת להיות גדולה משנת התחלה' : 'To Year must be greater than From Year'}`
                    );
                }
            });
        }

        if (errors.length > 0) {
            return {
                isValid: false,
                errorMessage: errors.join('\n')
            };
        }

        return {
            isValid: true
        };
    }

    buildDecimalFormData() {
        const data = buildDecimalData(
            JSON.parse(JSON.stringify(this.formData)),
            Object.values(FORM_FIELDS)
        );
        // Discounts are not in FORM_FIELDS metadata — convert separately
        if (Array.isArray(data.Discounts)) {
            data.Discounts = data.Discounts.map((d) => ({
                ...d,
                DiscountPercentage:
                    typeof d.DiscountPercentage === 'number'
                        ? d.DiscountPercentage / 100
                        : d.DiscountPercentage
            }));
        }
        return data;
    }

    buildApiPayload() {
        // Convert Account ID to Producer ID (like Pension does with KerenNo)
        const decimalData = this.buildDecimalFormData();
        const producerId =
            this.carrierProducerMap[this.formData.ProducerID] ||
            this.selectedProducer;
        return buildRiskPayload(
            { ...decimalData, ProducerID: producerId },
            this.formData.FamilyState
        );
    }

    getFieldsMetaForComparison() {
        const comboboxOptionsMap = {
            ProducerID: this._carriersOptions,
            RiskType: this.filteredRiskTypes,
            Gender: this._genderOptions,
            FamilyState: this._maritalStatusOptions
        };

        return Object.values(FORM_FIELDS)
            .sort((a, b) => a.order - b.order)
            .map((field) => ({
                key: field.key,
                label: this.isHebrewUI ? field.label.he : field.label.en,
                type: field.type,
                ...(field.type === 'combobox' && {
                    isCombobox: true,
                    options: comboboxOptionsMap[field.key] || []
                })
            }));
    }

    // Atomically restores the producer-identity group:
    // ProducerID, RiskType, Profession, and the derived selectedProducer filter state.
    revertProducerGroup() {
        this.formData = {
            ...this.formData,
            ProducerID: this.existedPolicyFormData.ProducerID || '',
            RiskType: this.existedPolicyFormData.RiskType || '',
            Profession: this.existedPolicyFormData.Profession || ''
        };
        const carrier = this._carriersOptions.find(
            (c) => c.value === this.formData.ProducerID
        );
        this.selectedProducer = carrier?.ProFin__ProducerID_2TEAM__c;
        this.updateFilteredRiskTypes();
        this.dispatchChangeEvent();
    }

    handleRevertField(event) {
        const { fieldKey } = event.detail;
        if (!fieldKey || !this.existedPolicyFormData) return;

        // ProducerID and RiskType are part of the producer-identity group —
        // revert all three fields atomically to avoid impossible states.
        if (fieldKey === 'ProducerID' || fieldKey === 'RiskType') {
            this.revertProducerGroup();
            this._flashReverted(fieldKey);
            return;
        }

        const originalValue = this.existedPolicyFormData[fieldKey];
        this.formData = { ...this.formData, [fieldKey]: originalValue };
        this._flashReverted(fieldKey);
        this.dispatchChangeEvent();
    }

    handleRevertDiscounts() {
        this.formData = {
            ...this.formData,
            Discounts: JSON.parse(
                JSON.stringify(this.existedPolicyFormData?.Discounts || [])
            )
        };
        this.dispatchChangeEvent();
    }

    @api
    revertAll() {
        this.handleRevertAll();
    }

    handleRevertAll() {
        this.formData = JSON.parse(JSON.stringify(this.existedPolicyFormData));
        // revertProducerGroup re-syncs derived filter state + dispatches change event.
        this.revertProducerGroup();
    }

    _flashReverted(fieldKey) {
        const wrapper = this.template.querySelector(
            `[data-field-key="${fieldKey}"]`
        );
        if (!wrapper) return;
        wrapper.classList.remove('field-reverted');
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        requestAnimationFrame(() => {
            wrapper.classList.add('field-reverted');
            wrapper.addEventListener(
                'animationend',
                () => wrapper.classList.remove('field-reverted'),
                { once: true }
            );
        });
    }

    dispatchChangeEvent() {
        this.dispatchEvent(
            new CustomEvent('formchange', {
                detail: {
                    detectedChangeType: this.detectedChangeType,
                    hasChanges: this.hasChanges()
                }
            })
        );
    }

    @api triggerCancel() {
        this.handleCancel();
    }

    @api triggerNext() {
        this.handleNext();
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }

    handleNext() {
        console.log('=== Risk Form handleNext DEBUG ===');
        console.log(
            'formData before validation:',
            JSON.stringify(this.formData, null, 2)
        );

        const validation = this.validate();
        console.log('validation result:', validation);

        if (!validation.isValid) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: this.isHebrewUI ? 'שגיאה' : 'Error',
                    message: validation.errorMessage,
                    variant: 'error'
                })
            );
            this.dispatchEvent(
                new CustomEvent('validationerror', {
                    detail: { errorMessage: validation.errorMessage }
                })
            );
            return;
        }

        // Additional payload validation
        const payload = this.buildApiPayload();
        console.log('Built API payload:', JSON.stringify(payload, null, 2));

        const payloadValidation = validateRiskPayload(payload, this.isHebrewUI);
        console.log('Payload validation result:', payloadValidation);

        if (!payloadValidation.isValid) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: this.isHebrewUI ? 'שגיאה' : 'Error',
                    message: payloadValidation.errors.join('\n'),
                    variant: 'error'
                })
            );
            return;
        }

        console.log('✅ Dispatching next event with formData and payload');
        this.dispatchEvent(
            new CustomEvent('next', {
                detail: {
                    formData: this.formData,
                    decimalFormData: this.buildDecimalFormData(),
                    originalData: this.existedPolicyFormData,
                    fieldsMeta: this.getFieldsMetaForComparison(),
                    payload: payload,
                    detectedChangeType: this.detectedChangeType
                }
            })
        );
    }
}

export { RISK_SUMMARY_FIELDS, RISK_COVERAGE_FIELDS } from './riskConfig';