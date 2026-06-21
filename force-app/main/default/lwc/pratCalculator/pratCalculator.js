/* eslint-disable @lwc/lwc/no-async-operation */
import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import Id from '@salesforce/user/Id';

// controllers
import getCalculationFormData from '@salesforce/apex/PoliciesController.getCalculationFormData';
import getClientFormData from '@salesforce/apex/PoliciesController.getClientFormData';
import createOperation from '@salesforce/apex/PoliciesController.createOperation';
import getCombinedPolicyData from '@salesforce/apex/PoliciesController.getCombinedPolicyData';
import getPicklistOptions from '@salesforce/apex/PoliciesController.getPicklistOptions';
import submitCalculateJob from '@salesforce/apex/PoliciesController.submitCalculateJob';
import submitRiskCalculateJob from '@salesforce/apex/PoliciesController.submitRiskCalculateJob';
import submitProvidentEducationFundCalculateJob from '@salesforce/apex/PoliciesController.submitProvidentEducationFundCalculateJob';
import pollCalculateJob from '@salesforce/apex/PoliciesController.pollCalculateJob';
import getCarriers from '@salesforce/apex/PoliciesController.getCarriers';
import getRecordTypes from '@salesforce/apex/PoliciesController.getRecordTypes';
import saveOperationFormsData from '@salesforce/apex/FormsController.saveOperationFormsData';

// labels
import labelSuccess from '@salesforce/label/c.Success_Notification';
import labelError from '@salesforce/label/c.Error';
import labelSelectPolicyType from '@salesforce/label/c.Select_Policy_Type';
import labelComingSoon from '@salesforce/label/c.Calculator_Coming_Soon';
import labelUnsupportedPolicyType from '@salesforce/label/c.Calculator_Unsupported_Policy_Type';

// Results view configs, pension fund data, and pension payload builder
import {
    PENSION_SUMMARY_FIELDS,
    PENSION_COVERAGE_FIELDS,
    PENSION_FUND_DATA
} from 'c/pensionCalculatorForm';
import {
    RISK_SUMMARY_FIELDS,
    RISK_COVERAGE_FIELDS
} from 'c/riskCalculatorForm';
import { PROVIDENT_SUMMARY_FIELDS } from 'c/providentFundCalculatorForm';
import { EDUCATION_SUMMARY_FIELDS } from 'c/educationFundCalculatorForm';
import { utils } from 'c/utils';

const DETECTED_CHANGE = 'CHANGE';
const DETECTED_TRANSFER = 'TRANSFER';

export default class pratCalculator extends LightningElement {
    @track userId = Id;
    @track directionClass;
    @track isOperationCreated = false;
    @track openModel = false;
    @track isCalcLoading = true;

    @track carrierProducerMap = {};
    @track carriersOptions = [];
    @track genderOptions = [];
    @track maritalStatusOptions = [];
    @track AssurancePaymentsOptions = [
        {
            label: '0',
            value: '0'
        },
        {
            label: '60',
            value: '60'
        },
        {
            label: '120',
            value: '120'
        },
        {
            label: '180',
            value: '180'
        },
        {
            label: '240',
            value: '240'
        }
    ];
    @track RelationOptions = [];
    @track existedPolicyFormData = {};
    @track selectedData = [];
    @track calculatedPolicy;

    // New properties for comparison view
    @track currentFieldsMeta;
    @track currentOriginalData;
    @track currentPayload;

    @track selectedProductType;
    @track selectedCarrier;
    @track productTypeOptions;
    @track detectedPolicyType; // 'Pension_Fund' | 'Risk' | 'Provident_Funds' | 'Investment_Provident_Fund' | 'Education_Fund'

    @api selectedPolicies;
    @api selectedPolicy;
    @api recordId;
    @api isContact;
    @api actionType;
    @api isHebrew;

    @track customLabels = {};

    @track newPolicyFormData = {};

    // Detected change type: 'CHANGE' | 'TRANSFER' | null
    // Derived from child form changes; drives UI badge and Forms module payload
    @track detectedChangeType = null;
    @track childHasChanges = false;

    // Transfer type chosen by agent on sticky bar: '11' = Cancelled, '3' = Cleared
    @track transferPolicyStatusId = '11';

    // initials
    async connectedCallback() {
        this.setDirectionBasedOnLang();
        this.initLocalizedConfig();

        try {
            // Wait for all initial data to load
            await this.loadAllPicklists();
            await this.loadRecordTypeOptions();
            await this.loadCarriersOptions();
        } catch (error) {
            console.error('Error during initialization:', error);
        } finally {
            if (this.selectedPolicy) {
                await this.handleChangeModal();
                this.openModal = 'calculate';
            } else if (this.actionType === 'add') {
                this.openModal = 'calculateNewProduct';
            }

            // Modal logic runs after both finish (or fail)
            this.isCalcLoading = false;
        }
    }

    setDirectionBasedOnLang() {
        this.directionClass = this.isHebrew ? 'rtl' : 'ltr';
    }

    initLocalizedConfig() {
        this.RelationOptions = [
            {
                label: this.isHebrew ? 'בן/ת זוג' : 'Spouse',
                value: '1'
            },
            {
                label: this.isHebrew ? 'ילד/ה' : 'Child',
                value: '2'
            }
        ];
        this.RelatedPersonsGenderOptions = [
            { label: this.isHebrew ? 'זכר' : 'Male', value: true },
            { label: this.isHebrew ? 'נקבה' : 'Female', value: false }
        ];
        this.customLabels = {
            labelSelectPolicyType: labelSelectPolicyType,
            labelComingSoon: labelComingSoon,
            labelUnsupportedPolicyType: labelUnsupportedPolicyType,
            relatedPersonFirstNameLabel: this.isHebrew
                ? 'שם פרטי'
                : 'First Name',
            relatedPersonLastNameLabel: this.isHebrew
                ? 'שם משפחה'
                : 'Last Name',
            relatedPersonBirthDateLabel: this.isHebrew
                ? 'תאריך לידה'
                : 'Birthdate',
            relatedPersonIsMaleLabel: this.isHebrew ? 'האם זכר ?' : 'Is Male',
            relatedPersonsRelationLabel: this.isHebrew
                ? 'קשר למבוטח'
                : 'Relation',
            relatedPersonAddButtonLabel: this.isHebrew
                ? 'הוסף בן משפחה'
                : 'Add Related Person',
            relatedPersonsTitle: this.isHebrew
                ? 'בני משפחה / מוטבים'
                : 'Related Persons',
            carrierName: this.isHebrew ? 'שם החברה' : 'Company Name',
            productType: this.isHebrew ? 'סוג המוצר' : 'Product Type',
            productName: this.isHebrew ? 'שם המוצר' : 'Product Name'
        };
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title || '',
                message: message || '',
                variant: variant || 'info'
            })
        );
    }

    handleCloseModal() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    closeModal(top = false) {
        this.openModal = false;
        if (this.actionType === 'add') {
            this.calculatedPolicy = null;
            this.newPolicyFormData = {};
            this.existedPolicyFormData = {};
            this.detectedChangeType = null;
            this.currentPayload = null;
            this.selectedProductType = null;
        }
        if (top) {
            this.handleCloseModal();
        }
    }

    get cancelLabel() {
        return this.isHebrew ? 'ביטול' : 'Cancel';
    }

    get nextLabel() {
        return this.isHebrew ? 'הבא' : 'Next';
    }

    get isFooterNextDisabled() {
        return !this.effectiveActionType;
    }

    _activeCalculatorForm() {
        return (
            this.template.querySelector('c-pension-calculator-form') ||
            this.template.querySelector('c-risk-calculator-form') ||
            this.template.querySelector('c-provident-fund-calculator-form') ||
            this.template.querySelector('c-education-fund-calculator-form')
        );
    }

    handleFooterCancel() {
        const form = this._activeCalculatorForm();
        if (form) {
            form.triggerCancel();
        } else {
            this.closeModal(true);
        }
    }

    handleFooterNext() {
        const form = this._activeCalculatorForm();
        if (form) {
            form.triggerNext();
        }
    }

    // Child component event handlers
    handleChildCancel() {
        this.closeModal(true);
    }

    handleFormChange(event) {
        const prevType = this.detectedChangeType;
        this.detectedChangeType = event.detail.detectedChangeType || null;
        this.childHasChanges = event.detail.hasChanges || false;
        if (
            prevType === DETECTED_TRANSFER &&
            this.detectedChangeType !== DETECTED_TRANSFER
        ) {
            this.transferPolicyStatusId = '11';
        }
    }

    handleRevertAllClick() {
        const form = this._activeCalculatorForm();
        if (form && typeof form.revertAll === 'function') {
            form.revertAll();
        }
    }

    get revertAllLabel() {
        return this.isHebrew ? 'אפס שינויים' : 'Revert all changes';
    }

    get effectiveActionType() {
        if (this.actionType) return this.actionType;
        if (this.detectedChangeType === DETECTED_TRANSFER) return 'transfer';
        if (this.detectedChangeType === DETECTED_CHANGE) return 'change';
        return '';
    }

    handleChildNext(event) {
        const {
            formData,
            decimalFormData,
            originalData,
            fieldsMeta,
            payload,
            detectedChangeType,
            newMixPlans,
            existedMixPlans,
            newInvestmentPathId,
            existedInvestmentPathId
        } = event.detail;
        this.detectedChangeType = detectedChangeType || null;

        console.log('=== handleChildNext DEBUG ===');
        console.log(
            'formData received from child:',
            JSON.stringify(formData, null, 2)
        );

        // Store for compare view (percentage scale — human-readable)
        this.currentFieldsMeta = fieldsMeta;
        this.currentOriginalData = originalData;
        this.newPolicyFormData = JSON.parse(JSON.stringify(formData));
        this.currentPayload = payload;

        // Store decimal-scale form data for the Forms module save
        this.decimalNewPolicyFormData = decimalFormData
            ? JSON.parse(JSON.stringify(decimalFormData))
            : null;

        // Store MixPlans and InvestmentPathId for the Forms module save
        this.newMixPlans = newMixPlans || [];
        this.existedMixPlans = existedMixPlans || [];
        this.newInvestmentPathId = newInvestmentPathId ?? 0;
        this.existedInvestmentPathId = existedInvestmentPathId ?? 0;

        if (formData.KerenNo) {
            this.selectedCarrier = formData.KerenNo;
        }

        if (this.effectiveActionType === 'add') {
            // New policy — nothing to compare, go directly to calculation
            if (this.isRiskPolicy) {
                this.handleRiskCalculation(payload);
            } else {
                // Pension, Provident Fund, and Education Fund all use submitCalculateJob
                this.handlePensionCalculation(payload);
            }
        } else {
            this.openModal = 'compare';
        }
    }

    async handleRiskCalculation(payload) {
        console.log('=== handleRiskCalculation START ===');
        console.log('Payload:', JSON.stringify(payload, null, 2));
        console.log('userId:', this.userId);

        let calcSucceeded = false;
        try {
            this.closeModal(false);
            console.log('Modal closed');

            this.isCalcLoading = true;
            console.log('Loading spinner enabled');

            console.log('Calling submitRiskCalculateJob...');
            const result = await submitRiskCalculateJob({
                riskPayload: payload,
                userId: this.userId
            });

            console.log('submitRiskCalculateJob result:', result);

            if (result?.pending) {
                console.log(
                    '✅ Job pending, starting polling for job_id:',
                    result.job_id
                );
                this.currentJobId = result?.job_id;
                await this.pollJob(result?.job_id);
                calcSucceeded = !!this.calculatedPolicy;
            } else if (result?.error) {
                console.error('❌ API returned error:', result.error);
                this.showToast(
                    labelError,
                    result?.body ||
                        result?.error ||
                        'שגיאה בחישוב ביטוח סיכונים',
                    'error'
                );
            } else {
                console.warn('⚠️ Unexpected result structure:', result);
            }
        } catch (error) {
            console.error('❌ Exception in handleRiskCalculation:', error);
            console.error('Error body:', error?.body);
            console.error('Error message:', error?.message);
            console.error('Error stack:', error?.stack);
            this.showToast(
                labelError,
                error?.body?.message ||
                    error?.message ||
                    'תקלה פנימית במחשבון סיכונים',
                'error'
            );
        } finally {
            console.log('=== handleRiskCalculation FINALLY ===');
            console.log('Setting isCalcLoading to false');
            this.isCalcLoading = false;
            if (calcSucceeded) {
                this.openModal = this.isChangeAction
                    ? 'calculatorResult'
                    : 'isCalculatorResultNew';
            }
            console.log('openModal set to:', this.openModal);
        }
    }

    get isCompareModalOpen() {
        return this.openModal === 'compare';
    }

    get isCalculateModalOpen() {
        return this.openModal === 'calculate';
    }

    get isCalculateNewProductModalOpen() {
        return this.openModal === 'calculateNewProduct';
    }

    get isCalculatorResult() {
        return this.openModal === 'calculatorResult';
    }

    get isCalculatorResultNew() {
        return this.openModal === 'isCalculatorResultNew';
    }

    get isPensionPolicy() {
        return this.detectedPolicyType === 'Pension_Fund';
    }

    get isRiskPolicy() {
        return this.detectedPolicyType === 'Risk';
    }

    get isProvidentFundPolicy() {
        return (
            this.detectedPolicyType === 'Provident_Funds' ||
            this.detectedPolicyType === 'Investment_Provident_Fund'
        );
    }

    get isEducationFundPolicy() {
        return this.detectedPolicyType === 'Education_Fund';
    }

    get isGemelHishtalmutPolicy() {
        return this.isProvidentFundPolicy || this.isEducationFundPolicy;
    }

    get isUnsupportedPolicyType() {
        return (
            this.detectedPolicyType != null &&
            !this.isPensionPolicy &&
            !this.isRiskPolicy &&
            !this.isProvidentFundPolicy &&
            !this.isEducationFundPolicy
        );
    }

    get calculatorTitle() {
        const baseTitle = this.isHebrew ? 'מחשבון פוליסה' : 'Policy Calculator';

        const policyTypeName = this.selectedPolicy?.RecordType?.Name;
        if (policyTypeName) {
            return `${baseTitle} - ${policyTypeName}`;
        }

        const policyTypeLabel = this.newPolicyTypeOptions?.find(
            (o) => o.value === this.detectedPolicyType
        )?.label;
        if (policyTypeLabel) {
            return `${baseTitle} - ${policyTypeLabel}`;
        }

        return baseTitle;
    }

    get newPolicyTypeOptions() {
        return (this.productTypeOptions || []).filter(
            (o) =>
                o.value === 'Pension_Fund' ||
                o.value === 'Risk' ||
                o.value === 'Provident_Funds' ||
                o.value === 'Investment_Provident_Fund' ||
                o.value === 'Education_Fund'
        );
    }

    get isNewPolicyTypeNotSelected() {
        return !this.selectedProductType;
    }

    get isChangeAction() {
        return (
            this.effectiveActionType === 'change' ||
            this.effectiveActionType === 'transfer'
        );
    }

    get showPolicyOperationBadge() {
        return (
            this.detectedChangeType != null ||
            this.effectiveActionType === 'add'
        );
    }

    get showStickyBar() {
        return this.childHasChanges || this.showPolicyOperationBadge;
    }

    get isPolicyTransfer() {
        return this.detectedChangeType === DETECTED_TRANSFER;
    }

    get transferTypeOptions() {
        return [
            { label: 'ניוד מלא (ביטול)', value: '11' },
            { label: 'ניוד הפקדות בלבד (סילוק)', value: '3' }
        ];
    }

    handleTransferTypeChange(event) {
        this.transferPolicyStatusId = event.detail.value;
    }

    get policyOperationLabel() {
        if (this.effectiveActionType === 'add') return 'מוצר חדש';
        if (this.detectedChangeType === DETECTED_TRANSFER) {
            return 'ניוד פוליסה';
        }
        if (this.detectedChangeType === DETECTED_CHANGE) {
            return 'שינוי פוליסה';
        }
        return null;
    }

    get policyOperationBadgeClass() {
        const base = 'policy-operation-badge';
        if (this.effectiveActionType === 'add')
            return `${base} policy-operation-badge--add`;
        return this.isPolicyTransfer
            ? `${base} policy-operation-badge--transfer`
            : `${base} policy-operation-badge--change`;
    }

    get policyOperationIcon() {
        if (this.effectiveActionType === 'add') return 'utility:new';
        return this.isPolicyTransfer ? 'utility:warning' : 'utility:info';
    }

    /**
     * Builds the row data for the Changes Comparison modal.
     * Each row shows a field's old (original) and new (edited) values side-by-side.
     *
     * Value resolution order:
     *  1. Combobox fields — label looked up from fieldsMeta.options (covers most picklists).
     *  2. Fallback to formatCompareValue — handles booleans and context-dependent
     *     fields like InsuranceRoute whose options vary by fund (KerenNo).
     */
    get compareRowsForView() {
        if (!this.currentFieldsMeta) return [];

        return this.currentFieldsMeta.map((field) => {
            const isChanged =
                this.currentOriginalData[field.key] !==
                this.newPolicyFormData[field.key];

            // Translate a raw stored value to its human-readable label.
            // rowData supplies sibling field values for context-dependent lookups.
            const resolveLabel = (val, rowData) => {
                if (field.isCombobox && field.options?.length) {
                    const match = field.options.find(
                        (o) => String(o.value) === String(val)
                    );
                    if (match) return match.label;
                }
                return this.formatCompareValue(field.key, val, rowData);
            };

            return {
                key: field.key,
                label: field.label,
                oldValue: resolveLabel(
                    this.currentOriginalData[field.key],
                    this.currentOriginalData
                ),
                newValue: resolveLabel(
                    this.newPolicyFormData[field.key],
                    this.newPolicyFormData
                ),
                isChanged: isChanged,
                rowClass: isChanged ? 'highlight-changed-row' : ''
            };
        });
    }

    get currentResultsConfig() {
        if (this.isPensionPolicy) {
            return {
                summary: PENSION_SUMMARY_FIELDS,
                coverage: PENSION_COVERAGE_FIELDS
            };
        }
        if (this.isProvidentFundPolicy) {
            return { summary: PROVIDENT_SUMMARY_FIELDS, coverage: [] };
        }
        if (this.isEducationFundPolicy) {
            return { summary: EDUCATION_SUMMARY_FIELDS, coverage: [] };
        }
        // Risk (default)
        return { summary: RISK_SUMMARY_FIELDS, coverage: RISK_COVERAGE_FIELDS };
    }

    get summaryRowsForView() {
        const config = this.currentResultsConfig.summary;
        const calc = this.calculatedPolicy || {};
        const exist = this.selectedPolicy || {};

        return config.map((f) => ({
            label: this.isHebrew ? f.label.he : f.label.en,
            newValue: utils.formatValue(calc[f.newKey]),
            oldValue: f.existingKey
                ? utils.formatValue(exist[f.existingKey])
                : '-'
        }));
    }

    get coverageRowsForView() {
        const config = this.currentResultsConfig.coverage;
        const calc = this.calculatedPolicy || {};
        const exist = this.selectedData || {};

        return config.map((f) => {
            if (f.type === 'section') {
                return {
                    isSection: true,
                    label: this.isHebrew ? f.label.he : f.label.en
                };
            }
            return {
                label: this.isHebrew ? f.label.he : f.label.en,
                newValue: utils.formatValue(calc[f.newKey]),
                oldValue: f.existingKey
                    ? utils.formatValue(exist[f.existingKey])
                    : '-'
            };
        });
    }

    get anyModalIsOpen() {
        return (
            this.isCalcLoading ||
            this.isCalculateModalOpen ||
            this.isCompareModalOpen ||
            this.isCalculatorResult ||
            this.isCalculatorResultNew
        );
    }

    hasPolicyChanged() {
        return Object.keys(this.newPolicyFormData).some(
            (key) =>
                this.newPolicyFormData[key] !== this.existedPolicyFormData[key]
        );
    }

    /**
     * Translates raw field values to display labels for the comparison view.
     * Called as a fallback when the combobox options lookup in compareRowsForView
     * does not find a match (e.g. booleans have no options, and InsuranceRoute
     * options may belong to a different fund than the value being resolved).
     *
     * @param {string} key      - Field API key (e.g. 'IsPensionDisabilityProgressWcf')
     * @param {*}      value    - Raw stored value
     * @param {Object} rowData  - Full row data; used to resolve context-dependent
     *                            fields (e.g. KerenNo for InsuranceRoute lookup)
     * @returns {*} Human-readable label, or the raw value if no mapping exists
     */
    formatCompareValue(key, value, rowData) {
        if (
            key.startsWith('Is') ||
            typeof value === 'boolean' ||
            value === 'true' ||
            value === 'false'
        ) {
            const BOOL_LABELS = {
                true: this.isHebrew ? 'כן' : 'yes',
                false: this.isHebrew ? 'לא' : 'no'
            };
            return BOOL_LABELS[value?.toString()] ?? value;
        }

        // InsuranceRoute codes are fund-specific — the same code (e.g. '101')
        // maps to different labels in different funds.  We resolve using the
        // row's own KerenNo so old/new values each look up the correct fund.
        if (key === 'InsuranceRoute') {
            const fund = PENSION_FUND_DATA[String(rowData?.KerenNo)];
            const route = fund?.insuranceRoutes?.find(
                (r) => String(r.value) === String(value)
            );
            if (route) return route.label;
        }

        return value;
    }

    async confirmNewPolicyType() {
        if (!this.selectedProductType) return;
        this.detectedPolicyType = this.selectedProductType;
        this.isCalcLoading = true;
        try {
            const clientData = await getClientFormData({
                recordId: this.recordId,
                isContact: this.isContact
            });
            // Merge defaults (so forms receive a complete object) with client data.
            // For pension, this ensures fields like RateYield get their defaults.
            // For risk, initializeEmptyForm runs in connectedCallback and the setter merges on top.
            const pensionDefaults = {
                policyId: '',
                actionType: 'add',
                KerenNo: '',
                InsuranceRoute: '',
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
            this.newPolicyFormData =
                this.selectedProductType === 'Pension_Fund'
                    ? { ...pensionDefaults, ...clientData }
                    : { ...clientData };
        } catch (error) {
            console.error('Error loading client data for new policy:', error);
            this.newPolicyFormData = {};
        } finally {
            this.isCalcLoading = false;
        }
        this.openModal = 'calculate';
    }

    // asyncs
    async loadRecordTypeOptions() {
        try {
            const data = await getRecordTypes({
                objectName: 'ProFin__Life_Policy__c'
            });

            // Transform for combobox
            this.productTypeOptions = data.map((rt) => {
                return {
                    label: rt.Name, // or rt.toLabel if using labels
                    value: rt.DeveloperName
                };
            });
        } catch (error) {
            console.error('Error loading record types', error);
        }
    }

    async loadCarriersOptions() {
        try {
            const data = await getCarriers(); // imperative Apex call
            if (data) {
                this.carriersOptions = data.map((carrier) => {
                    this.carrierProducerMap[carrier?.Id] =
                        carrier?.ProFin__ProducerID_2TEAM__c;
                    return {
                        ...carrier,
                        label: carrier?.Name,
                        value: carrier?.Id
                    };
                });
            } else {
                this.showToast(
                    labelError,
                    `Error fetching carriers records`,
                    'error'
                );
            }
        } catch (error) {
            this.showToast(
                labelError,
                'Error fetching carriers records',
                'error'
            );
            throw error;
        }
    }

    async loadAllPicklists() {
        try {
            const [genderData, maritalData] = await Promise.all([
                getPicklistOptions({
                    sObjectApiName: 'Contact',
                    fieldApiName: 'ProFin__Gender__c'
                }),
                getPicklistOptions({
                    sObjectApiName: 'Contact',
                    fieldApiName: 'ProFin__Marital_Status__c'
                })
            ]);

            this.genderOptions = genderData;
            this.maritalStatusOptions = maritalData;
        } catch (error) {
            console.error('Error loading picklists:', error);
        }
    }

    handleProductTypeChangeNewEvent(event) {
        this.selectedProductType = event.detail.value;
    }

    handleCompareConfirm() {
        // User clicked "אשר" in compare modal - trigger API call
        if (this.isRiskPolicy) {
            console.log('✅ Routing to Risk calculation');
            this.handleRiskCalculation(this.currentPayload);
        } else {
            // Pension, Provident Fund, and Education Fund all use submitCalculateJob
            console.log('✅ Routing to Pension/Gemel/Hishtalmut calculation');
            this.handlePensionCalculation(this.currentPayload);
        }
    }

    async handlePensionCalculation(payload) {
        console.log('=== Pension final payload to API ===');
        console.log(JSON.stringify(payload, null, 2));

        let calcSucceeded = false;
        try {
            this.closeModal(false);
            this.isCalcLoading = true;

            // Provident Fund (Gemel) + Education Fund (Hishtalmut): payload is API-ready from builder.
            // MuzarType inside payload discriminates: 1 = Gemel, 2 = Hishtalmut.
            // Pension: Apex transforms salary/gender fields before sending.
            const result =
                this.isProvidentFundPolicy || this.isEducationFundPolicy
                    ? await submitProvidentEducationFundCalculateJob({
                          payload,
                          userId: this.userId
                      })
                    : await submitCalculateJob({
                          formData: payload,
                          calcType: 'pension',
                          userId: this.userId
                      });

            if (result?.pending) {
                this.currentJobId = result?.job_id;
                await this.pollJob(result?.job_id);
                calcSucceeded = !!this.calculatedPolicy;
            } else if (result?.error) {
                this.showToast(
                    labelError,
                    result?.body || result?.error || 'שגיאה בחישוב פנסיה',
                    'error'
                );
            } else {
                console.warn('⚠️ Unexpected result structure:', result);
            }
        } catch (error) {
            this.showToast(
                labelError,
                error?.body?.message ||
                    error?.message ||
                    'תקלה פנימית במחשבון פנסיה',
                'error'
            );
        } finally {
            this.isCalcLoading = false;
            if (calcSucceeded) {
                this.openModal = this.isChangeAction
                    ? 'calculatorResult'
                    : 'isCalculatorResultNew';
            }
        }
    }

    async pollJob(jobId) {
        console.log('=== pollJob START ===');
        console.log('jobId:', jobId);

        let tries = 0,
            MAX_TRIES = 20;
        const delay = (ms) =>
            new Promise((resolve) => window.setTimeout(resolve, ms));
        let result = null;
        let lastPollResult = null;

        /* eslint-disable no-await-in-loop */
        while (tries < MAX_TRIES) {
            console.log(`Poll attempt ${tries + 1}/${MAX_TRIES}`);
            let pollResult = await pollCalculateJob({ jobId });
            console.log(
                'Poll result (full):',
                JSON.stringify(pollResult, null, 2)
            );
            lastPollResult = pollResult;
            if (pollResult.done) {
                console.log('✅ Job done!');
                console.log(
                    'Full pollResult when done:',
                    JSON.stringify(pollResult, null, 2)
                );
                console.log('pollResult.result:', pollResult.result);
                console.log(
                    'pollResult.result stringified:',
                    JSON.stringify(pollResult.result, null, 2)
                );
                result = pollResult.result;
                break;
            }
            if (pollResult.isError || pollResult?.status === 'error') {
                console.error('❌ Job error:', pollResult);
                result = { apiError: pollResult?.error || 'שגיאה בחישוב' };
                break;
            }
            /* eslint-disable-next-line @lwc/lwc/no-async-operation */
            await delay(1500);
            tries++;
        }
        if (lastPollResult?.errors) {
            console.error('❌ API errors:', lastPollResult.errors);
            this.showToast(
                labelError,
                lastPollResult?.message || 'שגיאה מהשרת',
                'error'
            );
            return;
        }
        if (!result || result?.apiError) {
            console.error('❌ Polling timeout or error');
            this.showToast(
                labelError,
                result?.apiError || 'תקלה פנימית במחשבון - שאיבת סטטוס',
                'error'
            );
            return;
        }
        console.log('✅ Setting calculatedPolicy to:', result);
        this.calculatedPolicy = result;
        if (this.selectedPolicy) {
            console.log('Calling loadSelectedData()...');
            await this.loadSelectedData();
        }
        console.log('=== pollJob END ===');
    }

    async handleChangeModal() {
        const isContact = this.isContact;
        const policy = this.selectedPolicy;
        const policyId = policy?.Id;
        const carrierId = policy.ProFin__Carrier__c;
        const policyType = policy.RecordType.DeveloperName;

        // Detect policy type: Pension_Fund or Risk
        this.detectedPolicyType = policyType;

        this.selectedCarrier = carrierId;
        this.selectedProductType = policyType;

        try {
            const result = await getCalculationFormData({
                policyId,
                carrierId,
                isContact,
                nocache: Date.now()
            });
            this.newPolicyFormData = JSON.parse(JSON.stringify(result));
            this.existedPolicyFormData = JSON.parse(JSON.stringify(result));

            const relatedPersons = [];

            if (result.HasSecondaryInsured) {
                relatedPersons.push({
                    Birthdate: result.SpouseBirthDate || '',
                    FirstName: result.SpouseFirstName || '',
                    LastName: result.SpouseLastName || '',
                    isMale: result.SpouseGender === '1', // 1=male, 2=female
                    Pid: result.SpousePid || '',
                    RelationToClient: '1'
                });
            }

            if (result.FamilyMemberChildren?.length > 0) {
                result.FamilyMemberChildren.forEach((fm) => {
                    relatedPersons.push({
                        Birthdate: fm.Birthdate__c || '',
                        FirstName: fm.First_Name__c || '',
                        LastName: fm.Last_Name__c || '',
                        isMale: true, // Family_Member__c has no gender field — agent can change
                        Pid: fm.National_ID__c || '',
                        RelationToClient: '2'
                    });
                });
            }

            if (relatedPersons.length > 0) {
                this.newPolicyFormData.RelatedPersons = relatedPersons;
                this.existedPolicyFormData.RelatedPersons = relatedPersons.map(
                    (p) => ({ ...p })
                );
            }

            // For Risk: store Salesforce Account ID for fund number lookup
            // For Pension: KerenNo is returned correctly by Apex (pension fund number + VAT)
            //   -- the child component resolves the display key via getPensionFundKey(kerenNo)
            if (this.isRiskPolicy) {
                this.newPolicyFormData.ProducerID = carrierId;
                this.existedPolicyFormData.ProducerID = carrierId;
            }
        } catch (error) {
            console.error('Error loading calculation data:', error?.message);
            throw error;
        }
    }

    formatDateToDDMMYYYY(isoDateStr) {
        if (!isoDateStr) return '';
        const [year, month, day] = isoDateStr.split('-');
        return `${day}/${month}/${year}`;
    }

    async loadSelectedData() {
        try {
            const policyId = this.selectedPolicy.Id;
            this.selectedData = await getCombinedPolicyData({
                policyId: policyId,
                nocache: Date.now() // for forcing cache refresh in apex
            });
        } catch (error) {
            console.error('Error message:', error?.message);
            console.error('Error stack:', error?.stack);
        }
    }

    async handleCreateOperation() {
        this.isOperationCreated = true;
        try {
            const actionTypeMap = {
                cancel: 1,
                transfer: 2,
                change: 3,
                transfer_cancel: 4,
                add: 5
            };

            // Step 1: Create operation (UNCHANGED)
            const operationId = await createOperation({
                recordId: this.recordId,
                policyId: this.selectedPolicies[0]?.Id,
                operationType: actionTypeMap[this.effectiveActionType],
                isContact: this.isContact
            });
            console.log('Operation created: ', operationId);

            // Step 2: Save forms data via FormsController (NEW)
            try {
                const policyTypeMap = {
                    Pension_Fund: 'Pension',
                    Risk: 'Risk',
                    Provident_Funds: 'ProvidentFund',
                    Investment_Provident_Fund: 'InvestmentProvidentFund',
                    Education_Fund: 'EducationFund'
                };
                const policyType =
                    policyTypeMap[this.detectedPolicyType] || 'Pension';
                console.log('Saving forms data with policyType:', policyType);
                console.log(
                    'newPolicyFormData:',
                    JSON.stringify(this.newPolicyFormData, null, 2)
                );
                console.log(
                    'calculatedPolicy:',
                    JSON.stringify(this.calculatedPolicy, null, 2)
                );

                // Use decimal-scale form data so the Forms module (Apex) receives
                // values in the same format as the 2Team API (0-1 for percentages).
                const newPolicyForm = {
                    ...(this.decimalNewPolicyFormData || this.newPolicyFormData)
                };
                if (newPolicyForm.JoinDate) {
                    newPolicyForm.JoinDate = this.formatDateToDDMMYYYY(
                        newPolicyForm.JoinDate
                    );
                }
                if (newPolicyForm.BirthDate) {
                    newPolicyForm.BirthDate = this.formatDateToDDMMYYYY(
                        newPolicyForm.BirthDate
                    );
                }
                newPolicyForm.MixPlans = this.newMixPlans || [];
                newPolicyForm.InvestmentPathId = this.newInvestmentPathId ?? 0;
                // Internal metadata for Apex — stripped by FormsSnapshotService before serialization
                newPolicyForm._detectedChangeType = this.detectedChangeType;
                if (this.effectiveActionType === 'transfer') {
                    newPolicyForm._transferPolicyStatusId =
                        this.transferPolicyStatusId;
                }

                const existedPolicyForm =
                    this.effectiveActionType === 'change' ||
                    this.effectiveActionType === 'transfer'
                        ? { ...this.existedPolicyFormData }
                        : null;
                if (existedPolicyForm) {
                    existedPolicyForm.MixPlans = this.existedMixPlans || [];
                    existedPolicyForm.InvestmentPathId =
                        this.existedInvestmentPathId ?? 0;
                }

                await saveOperationFormsData({
                    operationId: operationId,
                    existedPolicyForm: existedPolicyForm,
                    newPolicyForm: newPolicyForm,
                    calculatorResults: this.calculatedPolicy,
                    policyType: policyType
                });
                console.log('Forms data saved for operation: ', operationId);
            } catch (formsError) {
                console.error(
                    'Error saving forms data:',
                    formsError?.body?.message || formsError?.message
                );
                this.showToast(
                    labelError,
                    'שגיאה בשמירת נתוני טפסים: ' +
                        (formsError?.body?.message || formsError?.message),
                    'warning'
                );
                // Continue - operation was created, just forms data failed
            }

            this.showToast(labelSuccess, 'פעולה נוצרה בהצלחה', 'success');
        } catch (error) {
            console.error('Error message:', error?.message);
            console.error('Error stack:', error?.stack);
            this.showToast(
                labelError,
                'שגיאה ביצירת פעולה: ' +
                    (error?.body?.message || error?.message),
                'error'
            );
        } finally {
            this.isOperationCreated = false;
            this.closeModal(true);
        }
    }
}

export {
    normalizedEqual,
    computeFormChanges,
    computeRouteChanges
} from './formChangeUtils';