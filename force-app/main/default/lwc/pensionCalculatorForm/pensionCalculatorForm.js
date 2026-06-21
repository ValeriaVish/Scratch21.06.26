/* eslint-disable @lwc/lwc/no-async-operation */
import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';
import {
    PENSION_FUND_DATA,
    PENSION_FUND_CATEGORY,
    PENSION_FUND_OPTIONS,
    getPensionFundKey,
    getPensionFundOptionsByFilters
} from './pensionConfig';
import { buildPensionPayload } from './pensionPayloadBuilder';
import { DIRECT_EXPENSES_DATA } from './pensionDirectExpensesConfig';
import {
    computeFormChanges,
    computeRouteChanges,
    computeChangedFieldsMap
} from './formChangeUtils';
import {
    applyPercentageDisplay,
    buildDecimalData
} from 'c/pratCalculatorPercentageUtils';

const DIRECT_EXPENSES_MAP = new Map(
    DIRECT_EXPENSES_DATA.map((d) => [
        d.investmentRouteId,
        d.directExpensesPercentage
    ])
);

/**
 * Opt-in list of form field keys that affect the policy operation type for the
 * Forms module. Insured-details fields (Gender, BirthDate, FamilyState,
 * RetireAge, RelatedPersons) and UI-only fields (policyId, actionType, VAT,
 * FundType) are intentionally excluded.
 *
 * To track an additional field: append its key here.
 * Investment routes are tracked separately via computeRouteChanges.
 */
const PENSION_TRACKED_KEYS = [
    'KerenNo',
    'InsuranceRoute',
    'SalaryCode',
    'Salary',
    'FreelancerDeposit',
    'BalanceForPension',
    'RateYield',
    'JoinDate',
    'ManagementFeeOfMonthlyAmount',
    'ManagementFeeOfAccumulatedAmount',
    'CompensationAllocationPercentage',
    'EmployerAllocationPercentage',
    'EmployeeAllocationPercentage',
    'IsPensionDisabilityProgressWcf',
    'IsPensionDisabilityFrancescaWcf',
    'IsPensionDisabilityConcessionWcf',
    'PensionEndInsuranceAgeWcf',
    'IsPensionRiskConcessionWcf',
    'AssurancePaymentsWcf'
];

/**
 * Formats an original (baseline) field value into a human-readable string
 * for display in the per-field change tooltip.
 *
 * @param {*} value - The original value from existedPolicyFormData
 * @param {Object} field - The field metadata object (key, kind, options, etc.)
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

export default class PensionCalculatorForm extends LightningElement {
    // @api properties passed from parent
    _policyData;
    // Guard: the parent re-assigns newPolicyFormData on every field change
    // and in handleChildNext, which re-triggers this setter and would wipe
    // user-edited routePercentages via initInvestmentRoutesFromData.
    // Safe because the component is destroyed (lwc:if) between calculator sessions.
    _policyDataInitialized = false;
    @api
    get policyData() {
        return this._policyData;
    }
    set policyData(value) {
        if (this._policyDataInitialized) return;
        this._policyData = value;
        if (value && Object.keys(value).length > 0) {
            this._policyDataInitialized = true;
            this.formData = JSON.parse(JSON.stringify(value));

            // Derive filter state from policy
            this.selectedFundType = value.FundType || '';

            const kerenNo = String(value.KerenNo || '');
            this.selectedFundKey = getPensionFundKey(kerenNo);

            // Derive producer VAT from the resolved fund key
            this.selectedProducerVat =
                PENSION_FUND_DATA[this.selectedFundKey]?.vat || '';

            // Resolve selectedCarrierId from already-loaded carriersOptions (if available)
            this._resolveCarrierIdFromVat();

            // Ensure the assigned KerenNo is valid under the current filter state.
            // If it's a legacy mismatch (e.g. policy type changed but KerenNo didn't), clear it.
            const validOptions = getPensionFundOptionsByFilters(
                this.selectedProducerVat,
                this.selectedFundType
            );
            const isValid = validOptions.some(
                (opt) => opt.value === this.selectedFundKey
            );

            if (!isValid && this.selectedFundKey !== '') {
                this.selectedFundKey = '';
            }

            this.formData.KerenNo = this.selectedFundKey;

            // Sync VAT from fund data so Apex can resolve ProducerId via carrier lookup
            const fundVat = PENSION_FUND_DATA[this.selectedFundKey]?.vat || '';
            this.formData.VAT = fundVat;

            this.updateInsuranceRouteOptions(this.selectedFundKey);
            this.detectAndSetSalaryCode();
            this.initInvestmentRoutesFromData(value.InvestmentRoutes);

            // Convert decimal values from Apex (e.g. 0.065) to display percentages
            // (e.g. 6.5) so the user sees human-readable numbers in the form inputs.
            // Must run after all init mutations and before the baseline snapshot.
            applyPercentageDisplay(this.formData, this.formFieldsMeta);

            // Snapshot AFTER all init mutations so the baseline accurately reflects
            // the fully-initialized form state (not a pre-mutation intermediate state).
            this.existedPolicyFormData = JSON.parse(
                JSON.stringify(this.formData)
            );

            // Snapshot fund type baseline.
            this._existedFundType = this.selectedFundType;
        }
    }

    // Pre-computed set of VATs that appear in PENSION_FUND_DATA, used to filter carriers
    static _pensionVats = new Set(
        Object.values(PENSION_FUND_DATA).map((f) => f.vat)
    );

    @track _carriersOptions = [];
    @api
    get carriersOptions() {
        return this._carriersOptions;
    }
    set carriersOptions(value) {
        // Keep only carriers whose VAT matches a pension fund; deduplicate by VAT
        const seenVats = new Set();
        this._carriersOptions = (value || []).filter((carrier) => {
            const vat = String(carrier.ProFin__Vat_Number__c || '');
            if (
                !PensionCalculatorForm._pensionVats.has(vat) ||
                seenVats.has(vat)
            ) {
                return false;
            }
            seenVats.add(vat);
            return true;
        });

        // If policyData already set the VAT, resolve selectedCarrierId now
        if (this.selectedProducerVat && !this.selectedCarrierId) {
            this._resolveCarrierIdFromVat();
        }
    }

    @track _genderOptions = [];
    @api
    get genderOptions() {
        return this._genderOptions;
    }
    set genderOptions(value) {
        this._genderOptions = value;
    }

    @track _maritalStatusOptions = [];
    @api
    get maritalStatusOptions() {
        return this._maritalStatusOptions;
    }
    set maritalStatusOptions(value) {
        this._maritalStatusOptions = value;
    }

    _carrierProducerMap = {};
    @api
    get carrierProducerMap() {
        return this._carrierProducerMap;
    }
    set carrierProducerMap(value) {
        this._carrierProducerMap = value;
    }

    @api isHebrew;
    @api actionType;

    // Internal state
    @track formData = {};
    @track existedPolicyFormData = {};
    @track insuranceRouteOptions = [];
    @track selectedFundKey = '';

    // Filter state (UI only — not part of formData or the payload)
    @track selectedCarrierId = ''; // Account ID of the selected carrier
    @track selectedProducerVat = ''; // VAT of the selected carrier (for KerenNo filtering)
    @track selectedFundType = ''; // fund category filter ('2' = מקיפה, '3' = כללית)

    // Baseline for fund type filter — set once after policyData init, never mutated.
    _existedFundType = '';

    // Investment Routes state
    @track unifyMixTypes = true;
    @track routePercentages = {};
    _existedRoutePercentages = {};
    @track investmentRoutesNoDataWarning = false;
    @track investmentRoutesUnmatchedTracks = [];

    // Accordion open/close state — initialized once, then driven by user interaction
    @track _activeSections = null;
    _activeSectionsInitialized = false;

    @track AssurancePaymentsOptions = [
        { label: '0', value: '0' },
        { label: '60', value: '60' },
        { label: '120', value: '120' },
        { label: '180', value: '180' },
        { label: '240', value: '240' }
    ];

    @track RelationOptions = [];
    @track RelatedPersonsGenderOptions = [];
    @track customLabels = {};
    @track sectionsGroup = [];

    connectedCallback() {
        this.initLocalizedConfig();

        if (!this.formData || Object.keys(this.formData).length === 0) {
            this.initializeEmptyForm();
        }

        if (!this.formData.RelatedPersons) {
            this.formData.RelatedPersons = [];
        }

        // Populate insurance route options if fund key already set via policyData
        if (this.selectedFundKey) {
            this.updateInsuranceRouteOptions(this.selectedFundKey);
        }
    }

    get isHebrewUI() {
        return this.isHebrew !== false; // Default to true if not specified
    }

    // Filtered + deduplicated carrier options for the Producer combobox
    get pensionCarriersOptions() {
        return this._carriersOptions.map((c) => ({
            label: c.label || c.Name,
            value: c.value || c.Id
        }));
    }

    // Fund type options built from the existing PENSION_FUND_CATEGORY constant — no new config needed
    get fundTypeOptions() {
        return [
            {
                label: this.isHebrewUI ? 'מקיפה' : 'Comprehensive',
                value: PENSION_FUND_CATEGORY.COMPREHENSIVE
            },
            {
                label: this.isHebrewUI ? 'כללית' : 'General',
                value: PENSION_FUND_CATEGORY.GENERAL
            }
        ];
    }

    // KerenNo options filtered by both producer VAT and fund type
    get filteredKerenNoOptions() {
        return getPensionFundOptionsByFilters(
            this.selectedProducerVat,
            this.selectedFundType
        );
    }

    get isNextDisabled() {
        return !this.actionType;
    }

    get producerLabel() {
        return this.isHebrewUI ? 'יצרן' : 'Producer';
    }

    get fundTypeLabel() {
        return this.isHebrewUI ? 'סוג פוליסה' : 'Policy Type';
    }

    // Change detection for filter fields (Producer + Fund Type).
    // Producer is compared by VAT (from static config) — no timing dependency on carrier loading.
    get isProducerChanged() {
        if (this.actionType === 'add') return false;
        const existedVat =
            PENSION_FUND_DATA[this.existedPolicyFormData?.KerenNo]?.vat || '';
        return !!existedVat && this.selectedProducerVat !== existedVat;
    }

    get producerOriginalDisplayValue() {
        const existedVat =
            PENSION_FUND_DATA[this.existedPolicyFormData?.KerenNo]?.vat || '';
        if (!existedVat) return '';
        const carrier = this._carriersOptions.find(
            (c) => String(c.ProFin__Vat_Number__c || '') === existedVat
        );
        return carrier ? carrier.label || carrier.Name : '';
    }

    get isFundTypeChanged() {
        if (this.actionType === 'add') return false;
        return (
            !!this._existedFundType &&
            this.selectedFundType !== this._existedFundType
        );
    }

    get fundTypeOriginalDisplayValue() {
        if (!this._existedFundType) return '';
        const match = this.fundTypeOptions.find(
            (o) => o.value === this._existedFundType
        );
        return match ? match.label : this._existedFundType;
    }

    // Resolves selectedCarrierId from the loaded _carriersOptions using selectedProducerVat.
    // Called both from policyData setter (when carriers may not be loaded yet)
    // and from carriersOptions setter (when policyData may have arrived first).
    _resolveCarrierIdFromVat() {
        if (!this.selectedProducerVat || !this._carriersOptions.length) return;
        const match = this._carriersOptions.find(
            (c) =>
                String(c.ProFin__Vat_Number__c || '') ===
                this.selectedProducerVat
        );
        if (match) {
            this.selectedCarrierId = match.value || match.Id;
        }
    }

    // Returns the active (expanded) accordion sections.
    // Initialized once from the first two sections + investmentRoutes, then
    // kept stable so re-renders don't forcibly re-expand sections the user closed.
    get activeSections() {
        if (!this._activeSectionsInitialized && this.sections.length > 0) {
            const sectionTitles = this.sections
                .slice(0, 2)
                .map((sec) => sec.title);
            this._activeSections = sectionTitles;
            this._activeSectionsInitialized = true;
        }
        return this._activeSections || [];
    }

    handleSectionToggle(event) {
        this._activeSections = event.detail.openSections;
    }

    get firstSection() {
        return this.sections[0] || null;
    }

    // Sections that appear before the special Product Details block (index 0)
    get sectionsBeforeProduct() {
        return this.sections.slice(1, 2);
    }

    get remainingSections() {
        return this.sections.slice(2);
    }

    initLocalizedConfig() {
        this.RelationOptions = [
            { label: this.isHebrewUI ? 'בן/ת זוג' : 'Spouse', value: '1' },
            { label: this.isHebrewUI ? 'ילד/ה' : 'Child', value: '2' }
        ];

        this.RelatedPersonsGenderOptions = [
            { label: this.isHebrewUI ? 'זכר' : 'Male', value: true },
            { label: this.isHebrewUI ? 'נקבה' : 'Female', value: false }
        ];

        this.customLabels = {
            relatedPersonFirstNameLabel: this.isHebrewUI
                ? 'שם פרטי'
                : 'First Name',
            relatedPersonLastNameLabel: this.isHebrewUI
                ? 'שם משפחה'
                : 'Last Name',
            relatedPersonBirthDateLabel: this.isHebrewUI
                ? 'תאריך לידה'
                : 'Birthdate',
            relatedPersonIsMaleLabel: this.isHebrewUI ? 'האם זכר ?' : 'Is Male',
            relatedPersonsRelationLabel: this.isHebrewUI
                ? 'קשר למבוטח'
                : 'Relation',
            relatedPersonAddButtonLabel: this.isHebrewUI
                ? 'הוסף בן משפחה'
                : 'Add Related Person',
            relatedPersonsTitle: this.isHebrewUI
                ? 'בני משפחה / מוטבים'
                : 'Related Persons'
        };

        this.sectionsGroup = [
            {
                title: this.isHebrewUI ? 'מסלולי ביטוח' : 'Insurance Tracks',
                keys: ['KerenNo', 'InsuranceRoute']
            },
            {
                title: this.isHebrewUI ? 'פרטי המבוטח/מוטב' : 'Insured Details',
                keys: ['Gender', 'FamilyState', 'BirthDate', 'RetireAge']
            },
            {
                title: this.isHebrewUI ? 'כספים' : 'Funds',
                keys: [
                    'JoinDate',
                    'SalaryCode',
                    'Salary',
                    'FreelancerDeposit',
                    'RateYield',
                    'BalanceForPension',
                    'ManagementFeeOfMonthlyAmount',
                    'ManagementFeeOfAccumulatedAmount',
                    'CompensationAllocationPercentage',
                    'EmployerAllocationPercentage',
                    'EmployeeAllocationPercentage'
                ]
            },
            {
                title: this.isHebrewUI ? 'אחר' : 'Other',
                keys: [
                    'policyNumber',
                    'IsPensionDisabilityProgressWcf',
                    'IsPensionDisabilityFrancescaWcf',
                    'IsPensionDisabilityConcessionWcf',
                    'PensionEndInsuranceAgeWcf',
                    'IsPensionRiskConcessionWcf',
                    'AssurancePaymentsWcf'
                ]
            }
        ];
    }

    initializeEmptyForm() {
        this.formData = {
            policyId: '',
            policyNumber: '',
            actionType: this.actionType || '',
            KerenNo: '',
            InsuranceRoute: '',
            Gender: '',
            FamilyState: '',
            BirthDate: '',
            JoinDate: '',
            BalanceForPension: '',
            Salary: '',
            FreelancerDeposit: '',
            RetireAge: '',
            SalaryCode: '',
            RateYield: 0.0438,
            ManagementFeeOfMonthlyAmount: '',
            ManagementFeeOfAccumulatedAmount: '',
            CompensationAllocationPercentage: '',
            EmployerAllocationPercentage: '',
            EmployeeAllocationPercentage: '',
            RelatedPersons: [],
            IsPensionDisabilityProgressWcf: '',
            IsPensionDisabilityFrancescaWcf: '',
            IsPensionDisabilityConcessionWcf: '',
            PensionEndInsuranceAgeWcf: '',
            IsPensionRiskConcessionWcf: '',
            AssurancePaymentsWcf: ''
        };
        this.existedPolicyFormData = JSON.parse(JSON.stringify(this.formData));
    }

    // Getters
    get formFieldsMeta() {
        return [
            {
                key: 'policyNumber',
                label: this.isHebrewUI ? 'מספר פוליסה' : 'Policy Number',
                kind: 'text',
                required: true,
                isText: true
            },
            {
                key: 'KerenNo',
                label: !this.isHebrewUI ? 'Fund Identifier' : 'מזהה קרן',
                kind: 'combobox',
                required: true,
                options: this.filteredKerenNoOptions,
                allOptions: PENSION_FUND_OPTIONS,
                isCombobox: true
            },
            {
                key: 'InsuranceRoute',
                label: this.isHebrewUI ? 'מסלול ביטוחי' : 'Insurance Route',
                kind: 'combobox',
                required: true,
                options: this.insuranceRouteOptions || [],
                allOptions:
                    PENSION_FUND_DATA[this.existedPolicyFormData?.KerenNo]
                        ?.insuranceRoutes || [],
                isCombobox: true
            },
            {
                key: 'FamilyState',
                label: this.isHebrewUI ? 'מצב משפחתי' : 'Marital Status',
                required: true,
                type: 'combobox',
                options: this.maritalStatusOptions || [],
                isCombobox: true
            },
            {
                key: 'Gender',
                label: this.isHebrewUI ? 'מין' : 'Gender',
                required: true,
                type: 'combobox',
                options: this.genderOptions,
                isCombobox: true
            },
            {
                key: 'BirthDate',
                label: this.isHebrewUI ? 'תאריך לידה' : 'BirthDate',
                kind: 'date',
                required: true,
                isDate: true
            },
            {
                key: 'JoinDate',
                label: this.isHebrewUI ? 'תאריך הצטרפות' : 'Joining Date',
                kind: 'date',
                required: true,
                isDate: true
            },
            {
                key: 'BalanceForPension',
                label: this.isHebrewUI ? 'יתרה צבורה' : 'Accumulated Balance',
                kind: 'number',
                required: true,
                isNumber: true
            },
            ...(String(this.formData?.SalaryCode) !== '1'
                ? [
                      {
                          key: 'Salary',
                          label: this.isHebrewUI ? 'שכר' : 'Salary',
                          kind: 'number',
                          required: true,
                          isNumber: true
                      }
                  ]
                : []),
            ...(String(this.formData?.SalaryCode) === '1'
                ? [
                      {
                          key: 'FreelancerDeposit',
                          label: this.isHebrewUI
                              ? 'הפקדה חודשית ממוצעת (עצמאי)'
                              : 'Monthly Avg. Deposit (Independent)',
                          kind: 'number',
                          required: true,
                          isNumber: true
                      }
                  ]
                : []),
            {
                key: 'RetireAge',
                label: this.isHebrewUI ? 'גיל פרישה' : 'Retirement Age',
                kind: 'text',
                required: true,
                isText: true
            },
            {
                key: 'SalaryCode',
                label: this.isHebrewUI ? 'סוג עובד' : 'Employee Type',
                required: true,
                type: 'combobox',
                options: [
                    {
                        label: this.isHebrewUI ? 'שכיר' : 'Employee',
                        value: '0'
                    },
                    {
                        label: this.isHebrewUI ? 'עצמאי' : 'Freelancer',
                        value: '1'
                    }
                ],
                isCombobox: true
            },
            {
                key: 'RateYield',
                label: this.isHebrewUI
                    ? 'ריבית ברוטו (%)'
                    : 'Gross Interest Rate (%)',
                kind: 'number',
                required: true,
                isNumber: true,
                isPercentage: true
            },
            {
                key: 'ManagementFeeOfMonthlyAmount',
                label: this.isHebrewUI
                    ? 'דמי ניהול משוטף (%)'
                    : 'Ongoing Management Fee (%)',
                kind: 'number',
                required: true,
                isNumber: true,
                isPercentage: true
            },
            {
                key: 'ManagementFeeOfAccumulatedAmount',
                label: this.isHebrewUI
                    ? 'דמי ניהול מצבירה (%)'
                    : 'Accumulated Management Fee (%)',
                kind: 'number',
                required: true,
                isNumber: true,
                isPercentage: true
            },
            {
                key: 'CompensationAllocationPercentage',
                label: this.isHebrewUI
                    ? 'אחוז פיצויים (%)'
                    : 'Severance Percentage (%)',
                kind: 'number',
                required: true,
                isNumber: true,
                isPercentage: true
            },
            {
                key: 'EmployerAllocationPercentage',
                label: this.isHebrewUI
                    ? 'אחוז תגמולי מעביד (%)'
                    : 'Employer Contribution (%)',
                kind: 'number',
                required: true,
                isNumber: true,
                isPercentage: true
            },
            {
                key: 'EmployeeAllocationPercentage',
                label: this.isHebrewUI
                    ? 'אחוז תגמולי עובד (%)'
                    : 'Employee Contribution (%)',
                kind: 'number',
                required: true,
                isNumber: true,
                isPercentage: true
            },
            {
                key: 'IsPensionDisabilityProgressWcf',
                label: this.isHebrewUI
                    ? 'נכות מתפתחת'
                    : 'Progressive Disability',
                kind: 'checkbox',
                required: false,
                isCheckbox: true
            },
            {
                key: 'IsPensionDisabilityFrancescaWcf',
                label: this.isHebrewUI ? "פרנצ'יזה" : 'Franchise Period',
                kind: 'checkbox',
                required: false,
                isCheckbox: true
            },
            {
                key: 'IsPensionDisabilityConcessionWcf',
                label: this.isHebrewUI ? 'ויתור נכות' : 'Disability Waiver',
                kind: 'checkbox',
                required: false,
                isCheckbox: true
            },
            {
                key: 'PensionEndInsuranceAgeWcf',
                label: this.isHebrewUI
                    ? 'גיל תום תקופת ביטוח'
                    : 'Pension End Age',
                kind: 'text',
                required: true,
                isText: true,
                // End insurance age (PensionEndInsuranceAgeWcf) must not exceed retirement age (RetireAge)
                advancedValidation: (val, form) => {
                    const endAge = Number(val);
                    const retireAge = Number(form.RetireAge);
                    if (isNaN(endAge) || isNaN(retireAge)) return true;
                    if (endAge > retireAge) {
                        return this.isHebrewUI
                            ? `גיל תום תקופת ביטוח (${endAge}) לא יכול להיות גבוה מגיל פרישה (${retireAge})`
                            : `Pension End Age (${endAge}) cannot be higher than Retirement Age (${retireAge})`;
                    }
                    return true;
                }
            },
            {
                key: 'IsPensionRiskConcessionWcf',
                label: this.isHebrewUI ? 'ויתור שארים' : 'Survivors Waiver',
                kind: 'checkbox',
                required: false,
                isCheckbox: true
            },
            {
                key: 'AssurancePaymentsWcf',
                label: this.isHebrewUI
                    ? 'מספר תשלומים מאובטחים'
                    : 'Guaranteed Payment Count',
                required: true,
                type: 'combobox',
                options: this.AssurancePaymentsOptions || [],
                isCombobox: true
            }
        ];
    }

    get changedFieldsMap() {
        if (this.actionType === 'add') return new Map();
        const allKeys = (this.formFieldsMeta || []).map((f) => f.key);
        return computeChangedFieldsMap(
            this.formData,
            this.existedPolicyFormData,
            allKeys
        );
    }

    get setFormFields() {
        const changed = this.changedFieldsMap;
        return (this.formFieldsMeta || []).map((f) => {
            const isChanged = changed.has(f.key);
            const originalDisplayValue = isChanged
                ? formatOriginalValue(changed.get(f.key), f, this.isHebrewUI)
                : '';
            return {
                ...f,
                value: this.formData?.[f?.key],
                isChanged,
                originalDisplayValue,
                wrapperClass: isChanged
                    ? 'field-wrapper field-changed'
                    : 'field-wrapper'
            };
        });
    }

    get sections() {
        const visibleByKey = new Map(
            (this.setFormFields || []).map((f) => [f.key, f])
        );
        return (this.sectionsGroup || [])
            .map((g) => ({
                title: g.title,
                keys: g.keys,
                isDetailsSection: [
                    'Insured Details',
                    'פרטי המבוטח/מוטב'
                ].includes(g.title),
                fields:
                    (g.keys || [])
                        .map((k) => visibleByKey.get(k))
                        .filter(Boolean) || []
            }))
            .filter((sec) => sec.fields && sec.fields.length > 0);
    }

    get showRelatedPersonsSection() {
        return (
            String(this.formData?.FamilyState) === '2' ||
            this.formData?.RelatedPersons?.length > 0
        );
    }

    get relatedPersonsWithKeys() {
        const isMarried = String(this.formData?.FamilyState) === '2';
        return (this.formData.RelatedPersons || []).map((person, index) => ({
            ...person,
            key: person.Id || `temp_${index}`,
            index,
            canRemove: !(isMarried && String(person.RelationToClient) === '1')
        }));
    }

    // Investment Routes getters
    get hasInvestmentRoutes() {
        const routes =
            PENSION_FUND_DATA[this.selectedFundKey]?.investmentRoutes;
        return Array.isArray(routes) && routes.length > 0;
    }

    get investmentRoutesTableData() {
        const routes =
            PENSION_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];
        return routes.map((route) => {
            const entry = this.routePercentages[route.value] || {};
            const existedEntry =
                this._existedRoutePercentages[route.value] || {};
            // directExpenses in routePercentages is always the raw decimal fraction
            // from DIRECT_EXPENSES_MAP. Convert to percentage for display (0.0025 → 0.25).
            const rawDirectExpenses =
                entry.directExpenses != null
                    ? entry.directExpenses
                    : (DIRECT_EXPENSES_MAP.get(route.value) ?? null);
            const directExpensesDisplay =
                rawDirectExpenses != null
                    ? Math.round(rawDirectExpenses * 100 * 10000) / 10000
                    : null;

            const currentTagmulim =
                entry.tagmulim !== undefined ? entry.tagmulim : null;
            const currentPizuim =
                entry.pizuim !== undefined ? entry.pizuim : null;
            const existedTagmulim =
                existedEntry.tagmulim !== undefined
                    ? existedEntry.tagmulim
                    : null;
            const existedPizuim =
                existedEntry.pizuim !== undefined ? existedEntry.pizuim : null;
            const existedDirectExpenses =
                existedEntry.directExpenses != null
                    ? existedEntry.directExpenses
                    : (DIRECT_EXPENSES_MAP.get(route.value) ?? null);
            const existedDirectExpensesDisplay =
                existedDirectExpenses != null
                    ? Math.round(existedDirectExpenses * 100 * 10000) / 10000
                    : null;

            const routeChanged =
                String(currentTagmulim) !== String(existedTagmulim) ||
                String(currentPizuim) !== String(existedPizuim) ||
                String(rawDirectExpenses) !== String(existedDirectExpenses);

            const originalRouteLabel = routeChanged
                ? this.isHebrewUI
                    ? `תגמולים: ${existedTagmulim ?? '—'}, פיצויים: ${existedPizuim ?? '—'}, הוצאות: ${existedDirectExpensesDisplay ?? '—'}`
                    : `Tagmulim: ${existedTagmulim ?? '—'}, Pizuim: ${existedPizuim ?? '—'}, Expenses: ${existedDirectExpensesDisplay ?? '—'}`
                : '';

            return {
                key: route.value,
                value: route.value,
                label: route.label,
                tagmulim: currentTagmulim,
                pizuim: currentPizuim,
                directExpenses: directExpensesDisplay,
                isChanged: routeChanged,
                originalDisplayValue: originalRouteLabel
            };
        });
    }

    get tagmulimSum() {
        return Object.values(this.routePercentages).reduce(
            (sum, entry) => sum + (Number(entry.tagmulim) || 0),
            0
        );
    }

    get pizuimSum() {
        return Object.values(this.routePercentages).reduce(
            (sum, entry) => sum + (Number(entry.pizuim) || 0),
            0
        );
    }

    get tagmulimSumClass() {
        if (this.tagmulimSum === 100) return 'slds-text-color_success';
        if (this.tagmulimSum > 0) return 'slds-text-color_error';
        return '';
    }

    get pizuimSumClass() {
        if (this.pizuimSum === 100) return 'slds-text-color_success';
        if (this.pizuimSum > 0) return 'slds-text-color_error';
        return '';
    }

    get tagmulimColumnLabel() {
        if (this.unifyMixTypes) {
            return this.isHebrewUI
                ? 'תגמולים + פיצויים %'
                : 'Tagmulim + Pizuim %';
        }
        return this.isHebrewUI ? 'תגמולים %' : 'Tagmulim %';
    }

    get tagmulimSumText() {
        if (this.unifyMixTypes) {
            return this.isHebrewUI
                ? `סה"כ אחוזים תגמולים + פיצויים: ${this.tagmulimSum}% מתוך 100%`
                : `Total Tagmulim + Pizuim: ${this.tagmulimSum}% of 100%`;
        }
        return this.isHebrewUI
            ? `סה"כ אחוזים תגמולים: ${this.tagmulimSum}% מתוך 100%`
            : `Total Tagmulim: ${this.tagmulimSum}% of 100%`;
    }

    get pizuimSumText() {
        return this.isHebrewUI
            ? `סה"כ אחוזים פיצויים: ${this.pizuimSum}% מתוך 100%`
            : `Total Pizuim: ${this.pizuimSum}% of 100%`;
    }

    get investmentRoutesSectionLabel() {
        return this.isHebrewUI ? 'מסלולי השקעה' : 'Investment Routes';
    }

    get unifyToggleLabel() {
        return this.isHebrewUI
            ? 'החל מסלולים זהים על פיצויים ותגמולים'
            : 'Apply identical routes to Pizuim and Tagmulim';
    }

    get showNoDataWarning() {
        return this.hasInvestmentRoutes && this.investmentRoutesNoDataWarning;
    }

    get noDataWarningText() {
        return this.isHebrewUI
            ? 'לא נמצאו נתוני מסלולי השקעה שוטפים לפוליסה זו — אנא מלא את האחוזים ידנית'
            : 'No current investment route data found for this policy — please fill in percentages manually';
    }

    get showUnmatchedTracksWarning() {
        return (
            this.hasInvestmentRoutes &&
            this.investmentRoutesUnmatchedTracks.length > 0
        );
    }

    get unmatchedTracksText() {
        const names = this.investmentRoutesUnmatchedTracks.join(', ');
        return this.isHebrewUI
            ? `מסלולים מהפוליסה לא זוהו בתצורה: ${names}`
            : `Tracks from policy not found in config: ${names}`;
    }

    // Event handlers
    handleProducerChange(event) {
        const carrierId = event.detail.value;
        this.selectedCarrierId = carrierId;

        const carrier = this._carriersOptions.find(
            (c) => (c.value || c.Id) === carrierId
        );
        this.selectedProducerVat = String(carrier?.ProFin__Vat_Number__c || '');

        this._applyFilterCascade();
    }

    handleFundTypeChange(event) {
        this.selectedFundType = event.detail.value;
        this._applyFilterCascade();
    }

    // Revalidates the current KerenNo against the updated filter options.
    // If the selected fund is no longer in the filtered list, clears KerenNo
    // which cascades to InsuranceRoute, VAT, and investment routes.
    // Then, if exactly one fund option remains, auto-selects it (including
    // its default insurance route). If multiple options remain, leaves the
    // fund empty so the user can pick manually.
    _applyFilterCascade() {
        const options = this.filteredKerenNoOptions;
        const isStillValid = options.some(
            (opt) => opt.value === this.selectedFundKey
        );

        if (!isStillValid && this.selectedFundKey !== '') {
            this.selectedFundKey = '';
            this.formData.KerenNo = '';
            this.formData.InsuranceRoute = '';
            this.formData.VAT = '';
            this.routePercentages = {};
            this.updateInsuranceRouteOptions('');
        }

        if (!this.selectedFundKey && options.length === 1) {
            const autoKey = options[0].value;
            this.selectedFundKey = autoKey;
            this.formData.KerenNo = autoKey;
            this.formData.VAT = PENSION_FUND_DATA[autoKey]?.vat || '';
            this.routePercentages = {};
            this.updateInsuranceRouteOptions(autoKey);
            const defaultRoute = this.insuranceRouteOptions.find(
                (r) => r.isDefault
            );
            if (defaultRoute) {
                this.formData.InsuranceRoute = defaultRoute.value;
            }
        }

        this.dispatchChangeEvent();
    }

    handleInputChange(event) {
        const { name, type, value, checked } = event.target;
        const finalValue = type === 'checkbox' ? checked : value;

        if (name === 'SalaryCode') {
            this.formData = { ...this.formData, SalaryCode: value };
            this.dispatchChangeEvent();
            return;
        }

        if (name === 'KerenNo') {
            this.selectedFundKey = value;
            this.formData.KerenNo = value;
            this.formData.InsuranceRoute = '';
            // Sync VAT so Apex can resolve ProducerId via carrier lookup
            this.formData.VAT = PENSION_FUND_DATA[value]?.vat || '';
            // Clear investment route percentages so stale data from the previous fund doesn't persist
            this.routePercentages = {};
            this.updateInsuranceRouteOptions(value);

            // Auto-populate the default insurance route
            const defaultRoute = this.insuranceRouteOptions.find(
                (r) => r.isDefault
            );
            if (defaultRoute) {
                this.formData.InsuranceRoute = defaultRoute.value;
            }

            this.dispatchChangeEvent();
            return;
        }

        if (name === 'JoinDate') {
            this.formData = {
                ...this.formData,
                [name]: finalValue
            };
            // Re-evaluate routes since some are closed to joiners after June 2018
            this.updateInsuranceRouteOptions(this.selectedFundKey);

            // If the route was cleared due to filtering and there is a default route, select it
            if (
                !this.formData.InsuranceRoute &&
                this.insuranceRouteOptions.length > 0
            ) {
                const defaultRoute = this.insuranceRouteOptions.find(
                    (r) => r.isDefault
                );
                if (defaultRoute) {
                    this.formData.InsuranceRoute = defaultRoute.value;
                }
            }

            this.dispatchChangeEvent();
            return;
        }

        if (name === 'InsuranceRoute') {
            console.log(
                '[PensionCalculatorForm] Insurance Route changed:',
                finalValue
            );
        }

        if (name === 'FamilyState') {
            this.formData.FamilyState = finalValue;
            if (finalValue === '2') {
                // Married - add spouse if not exists
                if (
                    !this.formData.RelatedPersons ||
                    this.formData.RelatedPersons.length === 0
                ) {
                    this.formData.RelatedPersons = [
                        {
                            Birthdate: '',
                            FirstName: '',
                            LastName: '',
                            isMale: true,
                            Pid: '',
                            RelationToClient: '1' // Spouse
                        }
                    ];
                }
            } else {
                this.formData.RelatedPersons = [];
            }
            this.dispatchChangeEvent();
            return;
        }

        this.formData = {
            ...this.formData,
            [name]: finalValue
        };
        this.dispatchChangeEvent();
    }

    handleRelatedPersonChange(event) {
        const { index, field } = event.currentTarget.dataset;
        const value =
            event.target.type === 'checkbox'
                ? event.target.checked
                : (event.detail?.value ?? event.target.value);

        let related = [...(this.formData.RelatedPersons || [])];
        if (String(value) === 'true' || String(value) === 'false') {
            related[Number(index)][field] = String(value) === 'true';
        } else {
            related[Number(index)][field] = value;
        }
        this.formData.RelatedPersons = related;
        this.dispatchChangeEvent();
    }

    addRelatedPerson() {
        let related = [...(this.formData.RelatedPersons || [])];
        related.push({
            Birthdate: '',
            FirstName: '',
            LastName: '',
            isMale: true,
            Pid: '',
            RelationToClient: '2' // Child
        });
        this.formData.RelatedPersons = related;
        this.dispatchChangeEvent();
    }

    removeRelatedPerson(event) {
        const idx = Number(event.currentTarget.dataset.index);
        let related = [...(this.formData.RelatedPersons || [])];
        const person = related[idx];
        if (
            String(this.formData.FamilyState) === '2' &&
            String(person?.RelationToClient) === '1'
        ) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: this.isHebrewUI ? 'שגיאה' : 'Error',
                    message: this.isHebrewUI
                        ? 'לא ניתן להסיר בן/ת זוג כאשר המצב המשפחתי הוא נשוי/אה'
                        : 'Cannot remove spouse when marital status is married',
                    variant: 'error'
                })
            );
            return;
        }
        related.splice(idx, 1);
        this.formData.RelatedPersons = related;
        this.dispatchChangeEvent();
    }

    // Toggle unification of Tagmulim and Pizuim values, with confirmation if values differ
    async handleUnifyToggleChange(event) {
        const isUnified = event.target.checked;
        if (isUnified) {
            const hasConflict = Object.values(this.routePercentages).some(
                (entry) => {
                    const t = entry.tagmulim ?? 0;
                    const p = entry.pizuim ?? 0;
                    return Math.abs(t - p) > 0.5;
                }
            );
            if (hasConflict) {
                const confirmed = await LightningConfirm.open({
                    message: this.isHebrewUI
                        ? 'ערכי הפיצויים שונים מערכי התגמולים. הפעלת האיחוד תעדכן את כל ערכי הפיצויים לפי ערכי התגמולים. להמשיך?'
                        : 'Pizuim values differ from Tagmulim. Enabling unification will overwrite all Pizuim values with Tagmulim values. Continue?',
                    variant: 'header',
                    label: this.isHebrewUI
                        ? 'אישור איחוד מסלולים'
                        : 'Confirm Unification',
                    theme: 'warning'
                });
                if (!confirmed) {
                    event.target.checked = false;
                    return;
                }
            }
            this.unifyMixTypes = true;
            const updated = { ...this.routePercentages };
            Object.keys(updated).forEach((trackValue) => {
                updated[trackValue] = {
                    ...updated[trackValue],
                    pizuim: updated[trackValue].tagmulim
                };
            });
            this.routePercentages = updated;
            this.dispatchChangeEvent();
        } else {
            this.unifyMixTypes = false;
        }
    }

    handleInvestmentRouteChange(event) {
        const { trackValue, mixType } = event.target.dataset;
        const numericValue = parseFloat(event.target.value);
        const safeValue = isNaN(numericValue) ? null : numericValue;

        const current = this.routePercentages[trackValue] || {
            tagmulim: null,
            pizuim: null
        };
        const updated = { ...this.routePercentages };

        if (mixType === 'tagmulim') {
            updated[trackValue] = {
                tagmulim: safeValue,
                pizuim: this.unifyMixTypes ? safeValue : current.pizuim,
                directExpenses: current.directExpenses
            };
        } else if (mixType === 'pizuim') {
            updated[trackValue] = {
                ...current,
                pizuim: safeValue
            };
        } else if (mixType === 'directExpenses') {
            // User enters percentage (e.g. 0.25), store as decimal fraction (e.g. 0.0025)
            const decimalValue = safeValue !== null ? safeValue / 100 : null;
            updated[trackValue] = {
                ...current,
                directExpenses: decimalValue
            };
        }

        this.routePercentages = updated;
        this.dispatchChangeEvent();
    }

    detectAndSetSalaryCode() {
        const salary = Number(this.formData.Salary);
        const deposit = Number(this.formData.FreelancerDeposit);
        const hasSalary = !isNaN(salary) && salary > 0;
        const hasDeposit = !isNaN(deposit) && deposit > 0;

        if (hasSalary && hasDeposit) {
            this.formData.SalaryCode = '0';
            this.formData.FreelancerDeposit = 0;
            this.dispatchEvent(
                new ShowToastEvent({
                    title: this.isHebrewUI ? 'שים לב' : 'Warning',
                    message: this.isHebrewUI
                        ? 'נמצאו גם שכר וגם הפקדה עצמאי. ברירת המחדל היא שכיר - אנא בדוק ותקן אם נדרש.'
                        : 'Both Salary and Freelancer Deposit are populated. Defaulting to Employee - please verify and correct if needed.',
                    variant: 'warning'
                })
            );
        } else if (hasDeposit) {
            this.formData.SalaryCode = '1';
            this.formData.Salary = 0;
        } else if (hasSalary) {
            this.formData.SalaryCode = '0';
            this.formData.FreelancerDeposit = 0;
        }
        // Neither: leave SalaryCode empty — user must pick
    }

    initInvestmentRoutesFromData(investmentRoutes) {
        // Reset warnings on every call
        this.investmentRoutesNoDataWarning = false;
        this.investmentRoutesUnmatchedTracks = [];

        if (!Array.isArray(investmentRoutes) || investmentRoutes.length === 0) {
            this.investmentRoutesNoDataWarning = true;
            return;
        }

        const fundData =
            PENSION_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];

        const tagmulimRaw = {};
        const pizuimRaw = {};
        const unmatchedNames = [];

        for (const record of investmentRoutes) {
            const code = String(record.investmentPlanCode || '');
            const matchedTrack = fundData.find((t) => code.endsWith(t.value));
            if (!matchedTrack) {
                const name = record.trackName || code || '?';
                if (!unmatchedNames.includes(name)) {
                    unmatchedNames.push(name);
                }
                continue;
            }

            const tv = matchedTrack.value;
            const pct = Number(record.ongoingContributionPct) || 0;
            const dt = String(record.depositType);

            if (dt === '1') {
                pizuimRaw[tv] = (pizuimRaw[tv] || 0) + pct;
            } else if (dt === '2' || dt === '3') {
                tagmulimRaw[tv] = (tagmulimRaw[tv] || 0) + pct;
            }
        }

        if (unmatchedNames.length > 0) {
            this.investmentRoutesUnmatchedTracks = unmatchedNames;
        }

        const tagTotal = Object.values(tagmulimRaw).reduce((s, v) => s + v, 0);
        const pizTotal = Object.values(pizuimRaw).reduce((s, v) => s + v, 0);

        const allTrackValues = new Set([
            ...Object.keys(tagmulimRaw),
            ...Object.keys(pizuimRaw)
        ]);

        if (allTrackValues.size === 0) return;

        const routePercentages = {};
        for (const tv of allTrackValues) {
            routePercentages[tv] = {
                tagmulim:
                    tagTotal > 0
                        ? Math.round(
                              ((tagmulimRaw[tv] || 0) / tagTotal) * 10000
                          ) / 100
                        : null,
                pizuim:
                    pizTotal > 0
                        ? Math.round(
                              ((pizuimRaw[tv] || 0) / pizTotal) * 10000
                          ) / 100
                        : null,
                directExpenses: DIRECT_EXPENSES_MAP.get(tv) ?? null
            };
        }

        this.routePercentages = routePercentages;
        this._existedRoutePercentages = JSON.parse(
            JSON.stringify(routePercentages)
        );

        const TOLERANCE = 0.5;
        const isUnified = [...allTrackValues].every((tv) => {
            const entry = routePercentages[tv];
            const t = entry.tagmulim ?? 0;
            const p = entry.pizuim ?? 0;
            return Math.abs(t - p) <= TOLERANCE;
        });
        this.unifyMixTypes = isUnified;
    }

    updateInsuranceRouteOptions(fundKey) {
        const fund = PENSION_FUND_DATA[fundKey];
        let routes = fund ? fund.insuranceRoutes : [];

        // Filter out "closed to joiners" routes if join date is June 1, 2018 or later
        if (this.formData?.JoinDate) {
            const joinDate = new Date(this.formData.JoinDate);
            const cutoffDate = new Date('2018-06-01');
            if (joinDate >= cutoffDate) {
                routes = routes.filter(
                    (route) =>
                        !route.isClosed &&
                        !route.label.includes('סגור למצטרפים')
                );
            }
        }

        this.insuranceRouteOptions = routes;

        // If the currently selected route was filtered out, clear the selection
        if (
            this.formData.InsuranceRoute &&
            this.insuranceRouteOptions.length > 0 &&
            !this.insuranceRouteOptions.some(
                (r) => r.value === this.formData.InsuranceRoute
            )
        ) {
            this.formData.InsuranceRoute = '';
        }
    }

    // Public methods
    @api
    getFormData() {
        return this.formData;
    }

    @api
    hasChanges() {
        if (this.actionType === 'add') return false;
        const { hasChanges } = computeFormChanges(
            this.formData,
            this.existedPolicyFormData,
            PENSION_TRACKED_KEYS
        );
        return (
            hasChanges ||
            computeRouteChanges(
                this.routePercentages,
                this._existedRoutePercentages
            ).hasChanges
        );
    }

    get detectedChangeType() {
        if (this.actionType === 'add') return null;
        if (!this.existedPolicyFormData || !this.formData) return null;
        const formChanges = computeFormChanges(
            this.formData,
            this.existedPolicyFormData,
            PENSION_TRACKED_KEYS
        );
        const routeChanges = computeRouteChanges(
            this.routePercentages,
            this._existedRoutePercentages
        );
        if (formChanges.changedKeys.includes('KerenNo')) return 'TRANSFER';
        if (formChanges.hasChanges || routeChanges.hasChanges) return 'CHANGE';
        return null;
    }

    @api
    validate() {
        const form = this.formData;
        const fieldToGroup = {};
        for (let g of this.sections) {
            for (let k of g.keys) {
                fieldToGroup[k] = g.title;
            }
        }
        const metaLookup = {};
        for (let m of this.formFieldsMeta) {
            metaLookup[m.key] = m;
        }

        const missingByGroup = {};
        const advancedFailByGroup = {};

        for (let meta of Object.values(metaLookup)) {
            if (!meta.required) continue;
            const key = meta.key;
            const val = form[key];
            const groupLabel = String(fieldToGroup[key] || '');
            const fieldLabel = String(meta.label || key);
            // Check missing
            const isMissing =
                val === null ||
                val === undefined ||
                (typeof val === 'string' && val.trim() === '');
            if (isMissing) {
                if (!missingByGroup[groupLabel]) {
                    missingByGroup[groupLabel] = [];
                }
                missingByGroup[groupLabel].push(fieldLabel);
                continue; // No advanced validation if missing
            }
            // Advanced validation if specified — fn returns true (pass), false (fail), or a string error message
            if (typeof meta.advancedValidation === 'function') {
                const result = meta.advancedValidation(val, form, meta);
                if (result !== true) {
                    if (!advancedFailByGroup[groupLabel]) {
                        advancedFailByGroup[groupLabel] = [];
                    }
                    const msg =
                        typeof result === 'string' ? result : fieldLabel;
                    advancedFailByGroup[groupLabel].push(msg);
                }
            }
        }

        // Validate Related Persons fields only if the user has actually added any
        if ((this.formData.RelatedPersons || []).length > 0) {
            const relatedPersons = this.formData.RelatedPersons || [];

            relatedPersons.forEach((person, idx) => {
                const personText = this.isHebrewUI
                    ? 'בן משפחה'
                    : 'Family Member';
                const personLabel = `${personText} #${idx + 1}`;
                const missingFields = [];
                const isSpouse = String(person.RelationToClient) === '1';

                // Spouse only requires Birthdate; other relations require all name fields too
                if (!isSpouse) {
                    if (!person.FirstName || person.FirstName.trim() === '') {
                        missingFields.push(
                            this.isHebrewUI ? 'שם פרטי' : 'First Name'
                        );
                    }
                    if (!person.LastName || person.LastName.trim() === '') {
                        missingFields.push(
                            this.isHebrewUI ? 'שם משפחה' : 'Last Name'
                        );
                    }
                }
                if (!person.Birthdate) {
                    missingFields.push(
                        this.isHebrewUI ? 'תאריך לידה' : 'Birthdate'
                    );
                }

                if (missingFields.length > 0) {
                    if (!missingByGroup[personLabel]) {
                        missingByGroup[personLabel] = [];
                    }
                    missingByGroup[personLabel].push(...missingFields);
                }
            });
        }

        // Safety-net: married client must have at least one spouse entry
        if (String(this.formData.FamilyState) === '2') {
            const hasSpouse = (this.formData.RelatedPersons || []).some(
                (p) => String(p.RelationToClient) === '1'
            );
            if (!hasSpouse) {
                const groupLabel = this.isHebrewUI
                    ? 'בני משפחה / מוטבים'
                    : 'Related Persons';
                if (!missingByGroup[groupLabel]) {
                    missingByGroup[groupLabel] = [];
                }
                missingByGroup[groupLabel].push(
                    this.isHebrewUI ? 'נדרש בן/ת זוג' : 'Spouse required'
                );
            }
        }

        // Validate Investment Routes percentages
        if (this.hasInvestmentRoutes) {
            const invLabel = this.isHebrewUI
                ? 'מסלולי השקעה'
                : 'Investment Routes';
            if (this.tagmulimSum !== 100) {
                if (!advancedFailByGroup[invLabel]) {
                    advancedFailByGroup[invLabel] = [];
                }
                advancedFailByGroup[invLabel].push(
                    this.isHebrewUI
                        ? `סה"כ אחוזי תגמולים חייב להיות 100% (נוכחי: ${this.tagmulimSum}%)`
                        : `Tagmulim total must be 100% (current: ${this.tagmulimSum}%)`
                );
            }
            if (!this.unifyMixTypes && this.pizuimSum !== 100) {
                if (!advancedFailByGroup[invLabel]) {
                    advancedFailByGroup[invLabel] = [];
                }
                advancedFailByGroup[invLabel].push(
                    this.isHebrewUI
                        ? `סה"כ אחוזי פיצויים חייב להיות 100% (נוכחי: ${this.pizuimSum}%)`
                        : `Pizuim total must be 100% (current: ${this.pizuimSum}%)`
                );
            }
        }

        // Compose localized error messages
        let missingMsg = '';
        let invalidMsg = '';
        if (Object.keys(missingByGroup).length > 0) {
            missingMsg = `${this.isHebrewUI ? 'שדות חובה חסרים' : 'Missing required fields'}:\n`;
            for (let g in missingByGroup) {
                if (Object.prototype.hasOwnProperty.call(missingByGroup, g)) {
                    const fields = missingByGroup[g].join(', ');
                    missingMsg += `${this.isHebrewUI ? 'שדה' : 'Field'} - ${g}: ${fields}. \n`;
                }
            }
        }
        if (Object.keys(advancedFailByGroup).length > 0) {
            invalidMsg = `${this.isHebrewUI ? 'ערכים שגויים בשדות הבאים' : 'Invalid values in fields'}:\n`;
            for (let g in advancedFailByGroup) {
                if (
                    Object.prototype.hasOwnProperty.call(advancedFailByGroup, g)
                ) {
                    const fields = advancedFailByGroup[g].join(', ');
                    invalidMsg += `${this.isHebrewUI ? 'שדה' : 'Field'} - ${g}: ${fields}. \n`;
                }
            }
        }

        const errorMsg = [missingMsg, invalidMsg].filter(Boolean).join('\n');
        if (errorMsg) {
            return {
                isValid: false,
                errorMessage: errorMsg
            };
        }

        return {
            isValid: true
        };
    }

    buildDecimalFormData() {
        return buildDecimalData(this.formData, this.formFieldsMeta);
    }

    buildApiPayload() {
        return buildPensionPayload(this.buildDecimalFormData());
    }

    buildMixPlansArray() {
        const mixPlans = [];
        const routes =
            PENSION_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];

        for (const route of routes) {
            const entry = this.routePercentages[route.value] || {};
            const tagmulimPct = Number(entry.tagmulim) || 0;
            const pizuimPct = this.unifyMixTypes
                ? tagmulimPct
                : Number(entry.pizuim) || 0;
            // Prefer user-edited value; fall back to static config
            const directExpenses =
                entry.directExpenses != null
                    ? entry.directExpenses
                    : DIRECT_EXPENSES_MAP.get(route.value) || 0;

            if (tagmulimPct > 0) {
                mixPlans.push({
                    DirectExpenses: directExpenses,
                    Percent: tagmulimPct / 100,
                    PlanNumber: String(route.value),
                    TypeMix: 1
                });
            }

            if (pizuimPct > 0) {
                mixPlans.push({
                    DirectExpenses: directExpenses,
                    Percent: pizuimPct / 100,
                    PlanNumber: String(route.value),
                    TypeMix: 2
                });
            }
        }

        return mixPlans;
    }

    buildExistedMixPlansArray(investmentRoutes) {
        if (!Array.isArray(investmentRoutes) || investmentRoutes.length === 0) {
            return [];
        }

        const fundData =
            PENSION_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];
        const tagmulimRaw = {};
        const pizuimRaw = {};

        for (const record of investmentRoutes) {
            const code = String(record.investmentPlanCode || '');
            const matchedTrack = fundData.find((t) => code.endsWith(t.value));
            if (!matchedTrack) continue;

            const tv = matchedTrack.value;
            const pct = Number(record.ongoingContributionPct) || 0;
            const dt = String(record.depositType);

            if (dt === '1') {
                pizuimRaw[tv] = (pizuimRaw[tv] || 0) + pct;
            } else if (dt === '2' || dt === '3') {
                tagmulimRaw[tv] = (tagmulimRaw[tv] || 0) + pct;
            }
        }

        const tagTotal = Object.values(tagmulimRaw).reduce((s, v) => s + v, 0);
        const pizTotal = Object.values(pizuimRaw).reduce((s, v) => s + v, 0);
        const allTrackValues = new Set([
            ...Object.keys(tagmulimRaw),
            ...Object.keys(pizuimRaw)
        ]);

        const mixPlans = [];
        for (const tv of allTrackValues) {
            const directExpenses = DIRECT_EXPENSES_MAP.get(tv) || 0;

            const tagPct = tagTotal > 0 ? (tagmulimRaw[tv] || 0) / tagTotal : 0;
            if (tagPct > 0) {
                mixPlans.push({
                    DirectExpenses: directExpenses,
                    Percent: Math.round(tagPct * 10000) / 10000,
                    PlanNumber: String(tv),
                    TypeMix: 1
                });
            }

            const pizPct = pizTotal > 0 ? (pizuimRaw[tv] || 0) / pizTotal : 0;
            if (pizPct > 0) {
                mixPlans.push({
                    DirectExpenses: directExpenses,
                    Percent: Math.round(pizPct * 10000) / 10000,
                    PlanNumber: String(tv),
                    TypeMix: 2
                });
            }
        }

        return mixPlans;
    }

    // Atomically restores the entire product-identity group:
    // Producer (filter), Fund Type (filter), KerenNo, InsuranceRoute, VAT, investment routes.
    revertProductDetails() {
        // Restore filter state from the original fund's VAT
        const originalVat =
            PENSION_FUND_DATA[this.existedPolicyFormData.KerenNo]?.vat || '';
        this.selectedProducerVat = originalVat;
        const originalCarrier = this._carriersOptions.find(
            (c) => String(c.ProFin__Vat_Number__c || '') === originalVat
        );
        this.selectedCarrierId = originalCarrier
            ? originalCarrier.value || originalCarrier.Id || ''
            : '';
        this.selectedFundType = this._existedFundType;

        // Restore form data
        const kerenNo = this.existedPolicyFormData.KerenNo || '';
        this.selectedFundKey = kerenNo;
        this.formData = {
            ...this.formData,
            KerenNo: kerenNo,
            InsuranceRoute: this.existedPolicyFormData.InsuranceRoute || '',
            VAT: PENSION_FUND_DATA[kerenNo]?.vat || ''
        };

        // Restore investment routes
        this.routePercentages = JSON.parse(
            JSON.stringify(this._existedRoutePercentages)
        );

        // Re-sync derived options so dropdowns show the correct options list
        this.updateInsuranceRouteOptions(kerenNo);
        this.dispatchChangeEvent();
    }

    handleRevertProductGroup() {
        this.revertProductDetails();
    }

    handleRevertField(event) {
        const { fieldKey } = event.detail;
        if (!fieldKey || !this.existedPolicyFormData) return;

        // KerenNo and InsuranceRoute are part of the product-identity group —
        // revert all four fields atomically to avoid impossible states.
        if (fieldKey === 'KerenNo' || fieldKey === 'InsuranceRoute') {
            this.revertProductDetails();
            this._flashReverted(fieldKey);
            return;
        }

        const originalValue = this.existedPolicyFormData[fieldKey];

        if (fieldKey === 'JoinDate') {
            this.formData = {
                ...this.formData,
                JoinDate: originalValue
            };
            this.updateInsuranceRouteOptions(this.selectedFundKey);
        } else {
            this.formData = { ...this.formData, [fieldKey]: originalValue };
        }

        this._flashReverted(fieldKey);
        this.dispatchChangeEvent();
    }

    handleRevertRoute(event) {
        const { fieldKey: trackValue } = event.detail;
        if (!trackValue || !this._existedRoutePercentages) return;
        const existedEntry = this._existedRoutePercentages[trackValue];
        if (existedEntry !== undefined) {
            this.routePercentages = {
                ...this.routePercentages,
                [trackValue]: JSON.parse(JSON.stringify(existedEntry))
            };
        } else {
            const updated = { ...this.routePercentages };
            delete updated[trackValue];
            this.routePercentages = updated;
        }
        this.dispatchChangeEvent();
    }

    @api
    revertAll() {
        this.handleRevertAll();
    }

    handleRevertAll() {
        this.formData = JSON.parse(JSON.stringify(this.existedPolicyFormData));
        // revertProductDetails handles filter state, KerenNo, InsuranceRoute, VAT,
        // investment routes, and dispatchChangeEvent.
        this.revertProductDetails();
    }

    _flashReverted(fieldKey) {
        // Add a transient CSS class to the field wrapper for the green flash animation.
        // We query by data-field-key set on the wrapper in the template.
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

    getInvestmentPathId(mixPlans) {
        if (!mixPlans || mixPlans.length === 0) return 0;
        const distinctPlans = new Set(mixPlans.map((m) => m.PlanNumber));
        return distinctPlans.size === 1
            ? parseInt([...distinctPlans][0], 10)
            : 0;
    }

    handleNext() {
        const validation = this.validate();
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

        const rawNewMixPlans = this.hasInvestmentRoutes
            ? this.buildMixPlansArray()
            : [];
        const newInvestmentPathId = this.getInvestmentPathId(rawNewMixPlans);
        const newMixPlans = newInvestmentPathId > 0 ? [] : rawNewMixPlans;

        const rawExistedMixPlans = this.hasInvestmentRoutes
            ? this.buildExistedMixPlansArray(
                  this.existedPolicyFormData?.InvestmentRoutes
              )
            : [];
        const existedInvestmentPathId =
            this.getInvestmentPathId(rawExistedMixPlans);
        const existedMixPlans =
            existedInvestmentPathId > 0 ? [] : rawExistedMixPlans;

        this.dispatchEvent(
            new CustomEvent('next', {
                detail: {
                    formData: this.formData,
                    decimalFormData: this.buildDecimalFormData(),
                    originalData: this.existedPolicyFormData,
                    fieldsMeta: this.formFieldsMeta,
                    payload: this.buildApiPayload(),
                    detectedChangeType: this.detectedChangeType,
                    newMixPlans,
                    existedMixPlans,
                    newInvestmentPathId,
                    existedInvestmentPathId
                }
            })
        );
    }
}

export {
    PENSION_FUND_CATEGORY,
    PENSION_FUND_DATA,
    PENSION_FUND_OPTIONS,
    getPensionFundKey,
    getPensionFundOptionsByType,
    getPensionFundOptionsByFilters,
    PENSION_SUMMARY_FIELDS,
    PENSION_COVERAGE_FIELDS
} from './pensionConfig';
export { buildPensionPayload } from './pensionPayloadBuilder';