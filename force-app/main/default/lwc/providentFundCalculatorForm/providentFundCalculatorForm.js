/* eslint-disable @lwc/lwc/no-async-operation */
import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';
import {
    PROVIDENT_FUND_DATA,
    PROVIDENT_FUND_OPTIONS,
    PROVIDENT_FORM_FIELDS,
    getProvidentFundKey,
    getProvidentFundOptionsByFilters
} from './providentFundConfig';
import { buildProvidentFundPayload } from './providentFundPayloadBuilder';
import { DIRECT_EXPENSES_DATA } from './providentFundDirectExpensesConfig';
import {
    computeFormChanges,
    computeRouteChanges,
    computeChangedFieldsMap
} from './formChangeUtils';
import { pickAllowedFields } from './fieldUtils';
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
 * Fields that affect the policy operation type for the Forms module.
 * Investment routes are tracked separately via computeRouteChanges.
 */
const PROVIDENT_TRACKED_KEYS = [
    'KerenNo',
    'SalaryCode',
    'Salary',
    'FreelancerDeposit',
    'BalanceForKizva',
    'BalanceForCapital',
    'RateYield',
    'JoinDate',
    'ManagementFeeOfMonthlyAmount',
    'ManagementFeeOfAccumulatedAmount',
    'CompensationAllocationPercentage',
    'EmployerAllocationPercentage',
    'EmployeeAllocationPercentage'
];

/**
 * Formats an original (baseline) field value into a human-readable string
 * for display in the per-field change tooltip.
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

export default class ProvidentFundCalculatorForm extends LightningElement {
    _policyData;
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
            this.formData = pickAllowedFields(
                JSON.parse(JSON.stringify(value)),
                PROVIDENT_FORM_FIELDS
            );

            // Aggregate raw Balance__c rows from Apex into the form-layer keys.
            // Apex returns Balance__c records as { typeCode, amount } pairs;
            // the mapping (typeCode '1' -> Capital, '2'/'3' -> Kizva) is
            // form-layer business semantics that belongs here, not in the controller.
            let kizva = 0;
            let capital = 0;
            for (const b of value.Balances || []) {
                const amt = Number(b.amount) || 0;
                if (b.typeCode === '1') {
                    capital += amt;
                } else if (b.typeCode === '2' || b.typeCode === '3') {
                    kizva += amt;
                }
            }
            this.formData.BalanceForKizva = kizva;
            this.formData.BalanceForCapital = capital;

            this.selectedRecordType = value.RecordType || '';

            const kerenNo = String(value.KerenNo || '');
            this.selectedFundKey = getProvidentFundKey(kerenNo);

            // Fallback: when Apex returns a non-delimited Investment_Plan_Code__c
            // (e.g. "{vat}{padding}{kerenNo}") the Apex parser can't split it and
            // passes the full string through as KerenNo. Resolve by matching the
            // plan code's suffix against known fund keys — same `endsWith`
            // convention the per-track matcher already uses below.
            if (!PROVIDENT_FUND_DATA[this.selectedFundKey]) {
                const firstPlanCode = String(
                    value.InvestmentRoutes?.[0]?.investmentPlanCode || ''
                );
                if (firstPlanCode) {
                    const matchedKey = Object.keys(PROVIDENT_FUND_DATA)
                        .filter((k) => firstPlanCode.endsWith(k))
                        .sort((a, b) => b.length - a.length)[0];
                    if (matchedKey) {
                        this.selectedFundKey = matchedKey;
                    }
                }
            }

            this.selectedProducerVat =
                PROVIDENT_FUND_DATA[this.selectedFundKey]?.vat || '';

            this._resolveCarrierIdFromVat();

            const validOptions = getProvidentFundOptionsByFilters(
                this.selectedProducerVat,
                this.selectedRecordType
            );
            const isValid = validOptions.some(
                (opt) => opt.value === this.selectedFundKey
            );
            if (!isValid && this.selectedFundKey !== '') {
                this.selectedFundKey = '';
            }

            this.formData.KerenNo = this.selectedFundKey;
            this.formData.VAT =
                PROVIDENT_FUND_DATA[this.selectedFundKey]?.vat || '';

            this.detectAndSetSalaryCode();
            this.initInvestmentRoutesFromData(value.InvestmentRoutes);

            applyPercentageDisplay(this.formData, this.formFieldsMeta);

            this.existedPolicyFormData = JSON.parse(
                JSON.stringify(this.formData)
            );
        }
    }

    // Pre-computed VAT set for filtering carriersOptions
    static _providentVats = new Set(
        Object.values(PROVIDENT_FUND_DATA).map((f) => f.vat)
    );

    @track _carriersOptions = [];
    @api
    get carriersOptions() {
        return this._carriersOptions;
    }
    set carriersOptions(value) {
        const seenVats = new Set();
        this._carriersOptions = (value || []).filter((carrier) => {
            const vat = String(carrier.ProFin__Vat_Number__c || '');
            if (
                !ProvidentFundCalculatorForm._providentVats.has(vat) ||
                seenVats.has(vat)
            ) {
                return false;
            }
            seenVats.add(vat);
            return true;
        });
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

    @track formData = {};
    @track existedPolicyFormData = {};
    @track selectedFundKey = '';
    @track selectedCarrierId = '';
    @track selectedProducerVat = '';
    @track selectedRecordType = '';

    @track unifyMixTypes = true;
    @track routePercentages = {};
    _existedRoutePercentages = {};
    @track investmentRoutesNoDataWarning = false;
    @track investmentRoutesUnmatchedTracks = [];

    @track _activeSections = null;
    _activeSectionsInitialized = false;

    @track sectionsGroup = [];

    connectedCallback() {
        this.initLocalizedConfig();

        if (!this.formData || Object.keys(this.formData).length === 0) {
            this.initializeEmptyForm();
        }
    }

    get isHebrewUI() {
        return this.isHebrew !== false;
    }

    get providentCarriersOptions() {
        return this._carriersOptions.map((c) => ({
            label: c.label || c.Name,
            value: c.value || c.Id
        }));
    }

    get filteredKerenNoOptions() {
        return getProvidentFundOptionsByFilters(
            this.selectedProducerVat,
            this.selectedRecordType
        );
    }

    get isNextDisabled() {
        return !this.actionType;
    }

    get producerLabel() {
        return this.isHebrewUI ? 'יצרן' : 'Producer';
    }

    get isProducerChanged() {
        if (this.actionType === 'add') return false;
        const existedVat =
            PROVIDENT_FUND_DATA[this.existedPolicyFormData?.KerenNo]?.vat || '';
        return !!existedVat && this.selectedProducerVat !== existedVat;
    }

    get producerOriginalDisplayValue() {
        const existedVat =
            PROVIDENT_FUND_DATA[this.existedPolicyFormData?.KerenNo]?.vat || '';
        if (!existedVat) return '';
        const carrier = this._carriersOptions.find(
            (c) => String(c.ProFin__Vat_Number__c || '') === existedVat
        );
        return carrier ? carrier.label || carrier.Name : '';
    }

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

    get sectionsBeforeProduct() {
        return this.sections.slice(1, 2);
    }

    get remainingSections() {
        return this.sections.slice(2);
    }

    initLocalizedConfig() {
        this.sectionsGroup = [
            {
                title: this.isHebrewUI ? 'מסלולי השקעה' : 'Product Details',
                keys: ['KerenNo']
            },
            {
                title: this.isHebrewUI ? 'פרטי המבוטח/מוטב' : 'Insured Details',
                keys: ['Gender', 'BirthDate', 'RetireAge']
            },
            {
                title: this.isHebrewUI ? 'כספים' : 'Funds',
                keys: [
                    'JoinDate',
                    'SalaryCode',
                    'Salary',
                    'FreelancerDeposit',
                    'RateYield',
                    'BalanceForKizva',
                    'BalanceForCapital',
                    'ManagementFeeOfMonthlyAmount',
                    'ManagementFeeOfAccumulatedAmount',
                    'CompensationAllocationPercentage',
                    'EmployerAllocationPercentage',
                    'EmployeeAllocationPercentage'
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
            Gender: '',
            BirthDate: '',
            JoinDate: '',
            BalanceForKizva: '',
            BalanceForCapital: '',
            Salary: '',
            FreelancerDeposit: '',
            RetireAge: '',
            SalaryCode: '',
            RateYield: 0.04,
            ManagementFeeOfMonthlyAmount: '',
            ManagementFeeOfAccumulatedAmount: '',
            CompensationAllocationPercentage: '',
            EmployerAllocationPercentage: '',
            EmployeeAllocationPercentage: ''
        };
        this.existedPolicyFormData = JSON.parse(JSON.stringify(this.formData));
    }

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
                label: this.isHebrewUI ? 'מזהה קרן' : 'Fund Identifier',
                kind: 'combobox',
                required: true,
                options: this.filteredKerenNoOptions,
                allOptions: PROVIDENT_FUND_OPTIONS,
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
                key: 'BalanceForKizva',
                label: this.isHebrewUI
                    ? 'יתרה צבורה לקצבה'
                    : 'Accumulated Balance (Annuity)',
                kind: 'number',
                required: true,
                isNumber: true
            },
            {
                key: 'BalanceForCapital',
                label: this.isHebrewUI
                    ? 'יתרה צבורה להון'
                    : 'Accumulated Balance (Capital)',
                kind: 'number',
                required: false,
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
                required: false,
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
                fields:
                    (g.keys || [])
                        .map((k) => visibleByKey.get(k))
                        .filter(Boolean) || []
            }))
            .filter((sec) => sec.fields && sec.fields.length > 0);
    }

    // ── Investment Routes (MixType) getters ──────────────────────────────────

    get hasInvestmentRoutes() {
        const routes =
            PROVIDENT_FUND_DATA[this.selectedFundKey]?.investmentRoutes;
        return Array.isArray(routes) && routes.length > 0;
    }

    get investmentRoutesTableData() {
        const routes =
            PROVIDENT_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];
        return routes.map((route) => {
            const entry = this.routePercentages[route.value] || {};
            const existedEntry =
                this._existedRoutePercentages[route.value] || {};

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

    // ── Event handlers ────────────────────────────────────────────────────────

    handleProducerChange(event) {
        const carrierId = event.detail.value;
        this.selectedCarrierId = carrierId;
        const carrier = this._carriersOptions.find(
            (c) => (c.value || c.Id) === carrierId
        );
        this.selectedProducerVat = String(carrier?.ProFin__Vat_Number__c || '');
        this._applyFilterCascade();
    }

    _applyFilterCascade() {
        const options = this.filteredKerenNoOptions;
        const isStillValid = options.some(
            (opt) => opt.value === this.selectedFundKey
        );

        if (!isStillValid && this.selectedFundKey !== '') {
            this.selectedFundKey = '';
            this.formData.KerenNo = '';
            this.formData.VAT = '';
            this.routePercentages = {};
        }

        if (!this.selectedFundKey && options.length === 1) {
            const autoKey = options[0].value;
            this.selectedFundKey = autoKey;
            this.formData.KerenNo = autoKey;
            this.formData.VAT = PROVIDENT_FUND_DATA[autoKey]?.vat || '';
            this.routePercentages = {};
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
            this.formData.VAT = PROVIDENT_FUND_DATA[value]?.vat || '';
            this.routePercentages = {};
            this.dispatchChangeEvent();
            return;
        }

        this.formData = { ...this.formData, [name]: finalValue };
        this.dispatchChangeEvent();
    }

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
            updated[trackValue] = { ...current, pizuim: safeValue };
        } else if (mixType === 'directExpenses') {
            const decimalValue = safeValue !== null ? safeValue / 100 : null;
            updated[trackValue] = { ...current, directExpenses: decimalValue };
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
                        ? 'נמצאו גם שכר וגם הפקדה עצמאי. ברירת המחדל היא שכיר.'
                        : 'Both Salary and Freelancer Deposit are populated. Defaulting to Employee.',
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
    }

    initInvestmentRoutesFromData(investmentRoutes) {
        this.investmentRoutesNoDataWarning = false;
        this.investmentRoutesUnmatchedTracks = [];

        if (!Array.isArray(investmentRoutes) || investmentRoutes.length === 0) {
            this.investmentRoutesNoDataWarning = true;
            return;
        }

        const fundData =
            PROVIDENT_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];

        const tagmulimRaw = {};
        const pizuimRaw = {};
        const unmatchedNames = [];

        for (const record of investmentRoutes) {
            const code = String(record.investmentPlanCode || '');
            const matchedTrack = fundData.find((t) => code.endsWith(t.value));
            if (!matchedTrack) {
                const name = record.trackName || code || '?';
                if (!unmatchedNames.includes(name)) unmatchedNames.push(name);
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
            return (
                Math.abs((entry.tagmulim ?? 0) - (entry.pizuim ?? 0)) <=
                TOLERANCE
            );
        });
        this.unifyMixTypes = isUnified;
    }

    // ── Public API ────────────────────────────────────────────────────────────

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
            PROVIDENT_TRACKED_KEYS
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
            PROVIDENT_TRACKED_KEYS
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
            const isMissing =
                val === null ||
                val === undefined ||
                (typeof val === 'string' && val.trim() === '');
            if (isMissing) {
                if (!missingByGroup[groupLabel])
                    missingByGroup[groupLabel] = [];
                missingByGroup[groupLabel].push(fieldLabel);
                continue;
            }
            if (typeof meta.advancedValidation === 'function') {
                const result = meta.advancedValidation(val, form, meta);
                if (result !== true) {
                    if (!advancedFailByGroup[groupLabel])
                        advancedFailByGroup[groupLabel] = [];
                    advancedFailByGroup[groupLabel].push(
                        typeof result === 'string' ? result : fieldLabel
                    );
                }
            }
        }

        if (this.hasInvestmentRoutes) {
            const invLabel = this.isHebrewUI
                ? 'מסלולי השקעה'
                : 'Investment Routes';
            if (this.tagmulimSum !== 100) {
                if (!advancedFailByGroup[invLabel])
                    advancedFailByGroup[invLabel] = [];
                advancedFailByGroup[invLabel].push(
                    this.isHebrewUI
                        ? `סה"כ אחוזי תגמולים חייב להיות 100% (נוכחי: ${this.tagmulimSum}%)`
                        : `Tagmulim total must be 100% (current: ${this.tagmulimSum}%)`
                );
            }
            if (!this.unifyMixTypes && this.pizuimSum !== 100) {
                if (!advancedFailByGroup[invLabel])
                    advancedFailByGroup[invLabel] = [];
                advancedFailByGroup[invLabel].push(
                    this.isHebrewUI
                        ? `סה"כ אחוזי פיצויים חייב להיות 100% (נוכחי: ${this.pizuimSum}%)`
                        : `Pizuim total must be 100% (current: ${this.pizuimSum}%)`
                );
            }
        }

        let missingMsg = '';
        let invalidMsg = '';
        if (Object.keys(missingByGroup).length > 0) {
            missingMsg = `${this.isHebrewUI ? 'שדות חובה חסרים' : 'Missing required fields'}:\n`;
            for (let g in missingByGroup) {
                if (Object.prototype.hasOwnProperty.call(missingByGroup, g)) {
                    missingMsg += `${this.isHebrewUI ? 'שדה' : 'Field'} - ${g}: ${missingByGroup[g].join(', ')}. \n`;
                }
            }
        }
        if (Object.keys(advancedFailByGroup).length > 0) {
            invalidMsg = `${this.isHebrewUI ? 'ערכים שגויים בשדות הבאים' : 'Invalid values in fields'}:\n`;
            for (let g in advancedFailByGroup) {
                if (
                    Object.prototype.hasOwnProperty.call(advancedFailByGroup, g)
                ) {
                    invalidMsg += `${this.isHebrewUI ? 'שדה' : 'Field'} - ${g}: ${advancedFailByGroup[g].join(', ')}. \n`;
                }
            }
        }

        const errorMsg = [missingMsg, invalidMsg].filter(Boolean).join('\n');
        if (errorMsg) return { isValid: false, errorMessage: errorMsg };
        return { isValid: true };
    }

    buildDecimalFormData() {
        return buildDecimalData(this.formData, this.formFieldsMeta);
    }

    buildApiPayload() {
        return buildProvidentFundPayload(this.buildDecimalFormData());
    }

    buildMixPlansArray() {
        const mixPlans = [];
        const routes =
            PROVIDENT_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];

        for (const route of routes) {
            const entry = this.routePercentages[route.value] || {};
            const tagmulimPct = Number(entry.tagmulim) || 0;
            const pizuimPct = this.unifyMixTypes
                ? tagmulimPct
                : Number(entry.pizuim) || 0;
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
        if (!Array.isArray(investmentRoutes) || investmentRoutes.length === 0)
            return [];

        const fundData =
            PROVIDENT_FUND_DATA[this.selectedFundKey]?.investmentRoutes || [];
        const tagmulimRaw = {};
        const pizuimRaw = {};

        for (const record of investmentRoutes) {
            const code = String(record.investmentPlanCode || '');
            const matchedTrack = fundData.find((t) => code.endsWith(t.value));
            if (!matchedTrack) continue;

            const tv = matchedTrack.value;
            const pct = Number(record.ongoingContributionPct) || 0;
            const dt = String(record.depositType);

            if (dt === '1') pizuimRaw[tv] = (pizuimRaw[tv] || 0) + pct;
            else if (dt === '2' || dt === '3')
                tagmulimRaw[tv] = (tagmulimRaw[tv] || 0) + pct;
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
            if (tagPct > 0)
                mixPlans.push({
                    DirectExpenses: directExpenses,
                    Percent: Math.round(tagPct * 10000) / 10000,
                    PlanNumber: String(tv),
                    TypeMix: 1
                });
            const pizPct = pizTotal > 0 ? (pizuimRaw[tv] || 0) / pizTotal : 0;
            if (pizPct > 0)
                mixPlans.push({
                    DirectExpenses: directExpenses,
                    Percent: Math.round(pizPct * 10000) / 10000,
                    PlanNumber: String(tv),
                    TypeMix: 2
                });
        }
        return mixPlans;
    }

    revertProductDetails() {
        const originalVat =
            PROVIDENT_FUND_DATA[this.existedPolicyFormData.KerenNo]?.vat || '';
        this.selectedProducerVat = originalVat;
        const originalCarrier = this._carriersOptions.find(
            (c) => String(c.ProFin__Vat_Number__c || '') === originalVat
        );
        this.selectedCarrierId = originalCarrier
            ? originalCarrier.value || originalCarrier.Id || ''
            : '';

        const kerenNo = this.existedPolicyFormData.KerenNo || '';
        this.selectedFundKey = kerenNo;
        this.formData = {
            ...this.formData,
            KerenNo: kerenNo,
            VAT: PROVIDENT_FUND_DATA[kerenNo]?.vat || ''
        };
        this.routePercentages = JSON.parse(
            JSON.stringify(this._existedRoutePercentages)
        );
        this.dispatchChangeEvent();
    }

    handleRevertProductGroup() {
        this.revertProductDetails();
    }

    handleRevertField(event) {
        const { fieldKey } = event.detail;
        if (!fieldKey || !this.existedPolicyFormData) return;

        if (fieldKey === 'KerenNo') {
            this.revertProductDetails();
            this._flashReverted(fieldKey);
            return;
        }

        const originalValue = this.existedPolicyFormData[fieldKey];
        this.formData = { ...this.formData, [fieldKey]: originalValue };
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
        this.revertProductDetails();
    }

    _flashReverted(fieldKey) {
        const wrapper = this.template.querySelector(
            `[data-field-key="${fieldKey}"]`
        );
        if (!wrapper) return;
        wrapper.classList.remove('field-reverted');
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
    PROVIDENT_FUND_DATA,
    PROVIDENT_FUND_OPTIONS,
    PROVIDENT_FUND_RECORD_TYPE,
    getProvidentFundKey,
    getProvidentFundOptionsByFilters,
    PROVIDENT_SUMMARY_FIELDS
} from './providentFundConfig';