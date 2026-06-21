/* eslint-disable @lwc/lwc/no-async-operation */
import { LightningElement, wire, api, track } from 'lwc';
import {
    subscribe,
    unsubscribe,
    onError,
    isEmpEnabled
} from 'lightning/empApi';

import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';
import LightningConfirm from 'lightning/confirm';
import Id from '@salesforce/user/Id';

// Controllers
import shouldRefresh from '@salesforce/apex/PoliciesController.shouldRefresh';
import getPortfolioPdf from '@salesforce/apex/PoliciesController.getPortfolioPdf';
import sendPortfolioReport from '@salesforce/apex/PoliciesController.sendPortfolioReport';
import getPolicyDataByMonth from '@salesforce/apex/PoliciesController.getPolicyDataByMonth';
import updatePoliciesOffers from '@salesforce/apex/PoliciesController.updatePoliciesOffers';
import getPicklistOptions from '@salesforce/apex/PoliciesController.getPicklistOptions';
import getRecordTypes from '@salesforce/apex/PoliciesController.getRecordTypes';
import updatePolicies from '@salesforce/apex/PoliciesController.updatePolicies';
import getLifePoliciesGroupedByType from '@salesforce/apex/PoliciesController.getLifePoliciesGroupedByType';
import getElementaryPoliciesGroupedByType from '@salesforce/apex/PoliciesController.getElementaryPoliciesGroupedByType';
import getOperationsForPolicies from '@salesforce/apex/PoliciesController.getOperationsForPolicies';
import deleteFormOperation from '@salesforce/apex/FormsController.deleteFormOperation';
import deleteFormProcess from '@salesforce/apex/FormsController.deleteFormProcess';
import getFormProcessesForContact from '@salesforce/apex/FormsController.getFormProcessesForContact';

//Schems
import LIFE_POLICY_OBJECT from '@salesforce/schema/Life_Policy__c';
import ELEMENTARY_POLICY_OBJECT from '@salesforce/schema/Elementary_Policy__c';

//Labels
import labelCreateLifePolicy from '@salesforce/label/c.Create_Policy';
import labelCreateOpportunity from '@salesforce/label/c.Create_Sales_Opportunity';
import labelPolicyTypeSelection from '@salesforce/label/c.Select_Policy_Type_To_Create';
import labelCreateServiceRequest from '@salesforce/label/c.Create_Service_Request';
import labelSelectPolicyType from '@salesforce/label/c.Select_Policy_Type';
import labelErrorOnlyOnePolicy from '@salesforce/label/c.Please_select_only_one_policy';
import labelError from '@salesforce/label/c.Error';
import labelSuccessOfferAndPolicies from '@salesforce/label/c.Offer_created_and_policies_updated';
import labelSuccess from '@salesforce/label/c.Success_Notification';
import labelErrorFailedUpdatePolicy from '@salesforce/label/c.Failed_to_update_policies';
import labelErrorSelectLeastOnePolicy from '@salesforce/label/c.Please_select_at_least_one_policy';
import labelAddRecommendation from '@salesforce/label/c.Add_Recommendation';
import labelAddAction from '@salesforce/label/c.Add_Action';
import labelTotalAccumulation from '@salesforce/label/c.Total_Accumulation';

const SOURCE_FILTER_MAP = {
    'Pre-consultation': ['Mislaka', 'Har Habitoh'],
    Produkzia: ['Mislaka_2100', 'Insurance Company'],
    All: null
};

// Sources that are "known/expected" under Pre-consultation / All filter
const PRE_CONSULTATION_SOURCES = new Set(['Mislaka', 'Har Habitoh']);

// Raw picklist API value for "Active" status (Life: Policy_Status__c, Elementary: Status__c)
const ACTIVE_POLICY_STATUS_RAW = '1';

// ── Life Policy column sets ───────────────────────────────────────────────────

const LIFE_SAVINGS_COLUMNS = [
    'ProFin__Carrier__c',
    'ProFin__Policy_Number__c',
    'ProFin__Source__c',
    'ProFin__Insurance_Amount__c',
    'ProFin__Investment_Routes__r',
    'ProFin__Total_Management_Fee_Rate_from_Savings__c',
    'ProFin__Total_Management_Fee_Rate_from_Deposits__c',
    'ProFin__Has_Loan__c',
    'ProFin__Total_Accumulation__c',
    'ProFin__Annual_Deposit_Total__c',
    'ProFin__Total_Last_Deposit_Amount__c',
    'ProFin__Program_Type__c',
    'ProFin__Payout_Liquidity_Date__c',
    'ProFin__Policy_Status__c',
    'ProFin__Agent_Recommendations__c',
    'ProFin__First_Joining_Date__c',
    'ProFin__Data_Validity_Date__c'
];

const LIFE_INSURANCE_COLUMNS = [
    'ProFin__Carrier__c',
    'ProFin__Policy_Number__c',
    'ProFin__Source__c',
    'ProFin__Insurance_Amount__c',
    'ProFin__Policy_Coverages__r',
    'ProFin__Sell_Rep__c',
    'ProFin__Policy_Status__c',
    'ProFin__Agent_Recommendations__c',
    'ProFin__Premium__c',
    'ProFin__Insurance_Start_Date__c',
    'ProFin__End_Date_Of_The_Insurance_Period__c',
    'ProFin__Data_Validity_Date__c'
];

// Union of savings + insurance — used as fallback for any unknown Life record type.
// Coverage column is excluded — it only belongs to explicitly insurance-typed policies.
const LIFE_UNIVERSAL_COLUMNS = [
    ...new Set([...LIFE_SAVINGS_COLUMNS, ...LIFE_INSURANCE_COLUMNS])
].filter((f) => f !== 'ProFin__Policy_Coverages__r');

// ── Elementary Policy column set ─────────────────────────────────────────────

const ELEMENTARY_COLUMNS = [
    'ProFin__Insurance_Company__c',
    'ProFin__Policy_Number__c',
    'ProFin__Policy_Source__c',
    'ProFin__Cover_Amount__c',
    'ProFin__Policy_Coverages__r',
    'ProFin__Sell_Rep__c',
    'ProFin__Status__c',
    'ProFin__Premium_Amount__c',
    'ProFin__Insurance_Start_Date__c',
    'ProFin__Insurance_End_Date__c',
    'ProFin__Effective_Date__c'
];

// ── Life: record type → category mapping ─────────────────────────────────────

const LIFE_RECORD_TYPE_CATEGORY = {
    Executive_Insurance: 'savings',
    Education_Fund: 'savings',
    Investment_Portfolio: 'savings',
    Savings_Plan: 'savings',
    Risk: 'savings',
    Investment_Provident_Fund: 'savings',
    Mortgage_Risk: 'savings',
    Prat: 'savings',
    Provident_Funds: 'savings',
    Collateralized_Risk: 'savings',
    Fund_Consolidation: 'savings',
    Pension_Fund: 'savings', // columns overridden in LIFE_COLUMNS_OVERRIDE

    Life_Insurance: 'insurance',
    Loss_of_Working_Capacity: 'insurance',
    Health: 'insurance',
    Cancer_Compensation: 'insurance',
    Health_Critical_Illness_Insurance: 'insurance',
    Critical_Illness_Insurance: 'insurance',
    Insurance_Umbrella: 'insurance',
    Long_Term_Care_Insurance: 'insurance',
    Personal_Accident_Insurance: 'insurance',
    Service_Letters: 'insurance'
};

const LIFE_CATEGORY_COLUMNS = {
    savings: LIFE_SAVINGS_COLUMNS,
    insurance: LIFE_INSURANCE_COLUMNS
};

// ── Per-record-type column overrides (exceptions only) ───────────────────────

// Pension_Fund uses savings columns but with Fund_Type__c instead of Payout_Liquidity_Date__c
const PENSION_FUND_COLUMNS = LIFE_SAVINGS_COLUMNS.map((f) => {
    return f === 'ProFin__Payout_Liquidity_Date__c'
        ? 'ProFin__Fund_Type__c'
        : f;
});
const LIFE_COLUMNS_OVERRIDE = { Pension_Fund: PENSION_FUND_COLUMNS };

// Professional_Liability is the only elementary type with an extra Carrier__c column
const ELEMENTARY_COLUMNS_OVERRIDE = {
    Professional_Liability: ['ProFin__Carrier__c', ...ELEMENTARY_COLUMNS]
};

export default class PoliciesTable extends NavigationMixin(LightningElement) {
    @api recordId;
    @track userId = Id;
    @track isContact = false;
    @track error;
    @track directionClass = 'ltr'; // Default is LTR
    @track isHebrew = true; // Default is LTR
    @track isOperationCreated = false;
    @track fetchedByMonth = false;

    selectedSnapshotMonth = '';
    recommendationText = '';
    @track selectedActionRecommendation = '';
    @track actionRecommendationOptions = [];
    @track selectedPolicies = [];
    @track lifeGroupedPolicies = [];
    @track elementaryGroupedPolicies = [];
    @track offerRecordTypeOptions = [];
    @track lifeFieldLabels = {};
    @track elementaryFieldLabels = {};
    @track operations = [];
    @track selectedOperationIds = [];
    @track formProcesses = [];
    @track formIframeUrl = null;
    @track _openDropdownPolicyId = null;

    @track haveGrandTotalRecordTypes = new Set([
        'Education_Fund',
        'Fund_Consolidation',
        'Investment_Provident_Fund',
        'Pension_Fund',
        'Provident_Funds',
        'Savings_Plan',
        'Investment_Portfolio'
    ]);

    @track customLabels = {
        labelCreateLifePolicy: labelCreateLifePolicy,
        labelCreateOpportunity: labelCreateOpportunity,
        labelPolicyTypeSelection: labelPolicyTypeSelection,
        labelCreateServiceRequest: labelCreateServiceRequest,
        labelSelectPolicyType: labelSelectPolicyType,
        labelAddRecommendation: labelAddRecommendation,
        labelAddAction: labelAddAction,
        labelTotalAccumulation: labelTotalAccumulation
    };

    @track isMainLoading = true;
    @track isGeneratingReport = false;
    // Drives the "שלח דוח ללקוח" menu — disabled while a send is in flight.
    @track isSendingReport = false;
    @track operationsLoading = false;
    @track policyRecordTypePicked = false;

    @track openModal = null;
    @track selectedActionType;
    @track selectedOfferRecordTypeId;
    @track selectedOperationType = '';
    @track selectedPolicy;
    _lifeFieldLabelMap;
    _elementaryFieldLabelMap;

    selectedSourceFilter = 'All';
    selectedStatusFilter = 'All';
    // Raw API value → translated label maps, populated from Apex Schema describe
    lifePolicyStatusLabelMap = {};
    elementaryStatusLabelMap = {};
    sourcePicklistLabelMap = {};
    sourceLabelsReady = false;

    @track cdcSubs = [];
    @track _cdcTimer;
    @track lifeCdc = '/data/ProFin__Life_Policy__ChangeEvent';
    @track elemCdc = '/data/ProFin__Elementary_Policy__ChangeEvent';
    @track opCdc = '/data/ProFin__Operation__ChangeEvent';
    @track showFlow = false;
    @track flowInputs = [];
    @track flowApiName;

    renderedCallback() {
        // Overflow detection for recommendation and insight cells is now
        // handled inside the expandCollapseCell child component.
    }

    connectedCallback() {
        this.loadPicklistValues(
            'ProFin__Life_Policy__c',
            'ProFin__Action_Recommendation__c'
        );
        this.loadSourcePicklistLabels();
        const recordEditForm = this.template.querySelector(
            'lightning-record-edit-form'
        );
        this.setDirectionBasedOnLang();
        this.setLabels();
        if (!this.isValidRecordId()) {
            this.isMainLoading = false;
            this.showToast(labelError, 'Invalid record ID', 'error');
            console.error('Invalid record ID:', this.recordId);
        }
        if (recordEditForm) {
            recordEditForm.addEventListener(
                'success',
                this.handleSuccessOffer.bind(this)
            );
        }
        this.subscribeCdc();
        document.addEventListener('click', this.handleDropdownClickOutside);
        window.addEventListener(
            'scroll',
            this.handleDropdownCloseOnScroll,
            true
        );
    }

    setLabels() {
        this.customLabels.labelTotalPremium = !this.isHebrew
            ? 'Total Premium'
            : 'סך פרמיה';
        this.customLabels.labelGrandTotalAccumulation = !this.isHebrew
            ? 'Grand Total Accumulation'
            : 'סך חסכון מצטבר';
        this.customLabels.labelSnapshotMonthYear = !this.isHebrew
            ? 'Month/Year'
            : 'חודש/שנה';

        this.customLabels.labelClientReportButton = !this.isHebrew
            ? 'Download Client Report'
            : 'הפק דוח לקוח';
        this.customLabels.labelActions = !this.isHebrew ? 'Actions' : 'פעולות';
        this.customLabels.labelNoActions = !this.isHebrew
            ? 'No actions to display'
            : 'אין פעולות להצגה';
        this.customLabels.labelNewActionsWillAppear = !this.isHebrew
            ? 'New actions will appear here'
            : 'פעולות חדשות יופעו כאן';
        this.customLabels.labelFillForms = !this.isHebrew
            ? 'Fill Forms'
            : 'מילוי טפסים';
        this.customLabels.labelFormsInProgress = !this.isHebrew
            ? 'Forms in Progress'
            : 'טפסים בתהליך';
        this.customLabels.labelNoForms = !this.isHebrew
            ? 'No forms to display'
            : 'אין טפסים בתהליך להצגה';
        this.customLabels.labelNewFormsWillAppear = !this.isHebrew
            ? 'New forms will appear here'
            : 'טפסים חדשים יופעו כאן';
    }

    handleFlowClose() {
        this.showFlow = false;
    }

    handleFlowStatusChange(event) {
        const status = event.detail.status;
        if (status === 'FINISHED' || status === 'FINISHED_SCREEN') {
            this.showFlow = false;
        }
    }

    subscribeCdc() {
        if (!isEmpEnabled || !isEmpEnabled()) return;

        onError((err) => console.error('EMP API error', JSON.stringify(err)));
        [this.lifeCdc, this.elemCdc, this.opCdc].forEach((ch) => {
            subscribe(ch, -1, (msg) => this.handleCdcMessage(ch, msg))
                .then((sub) => this.cdcSubs.push(sub))
                .catch((e) => console.error('Subscribe failed', ch, e));
        });
    }

    disconnectedCallback() {
        (this.cdcSubs || []).forEach((sub) => {
            try {
                unsubscribe(sub, () => {});
            } catch (e) {
                console.log('e: ', e);
            }
        });
        this.cdcSubs = [];
        document.removeEventListener('click', this.handleDropdownClickOutside);
        window.removeEventListener(
            'scroll',
            this.handleDropdownCloseOnScroll,
            true
        );
    }

    _getCurrentPolicyIds() {
        const ids = new Set();
        (this.lifeGroupedPolicies || []).forEach((g) =>
            (g.policies || []).forEach((p) => ids.add(p.Id))
        );
        (this.elementaryGroupedPolicies || []).forEach((g) =>
            (g.policies || []).forEach((p) => ids.add(p.Id))
        );
        return ids;
    }

    async handleCdcMessage(channel, message) {
        try {
            if (channel.includes('ProFin__Operation')) {
                const nocache = Date.now();
                this.fetchOperations(nocache);
                return;
            }
            const p = message?.data?.payload || {};
            const hdr = p.ChangeEventHeader || p.changeEventHeader; // be tolerant to casing
            if (!hdr) return;

            const ids = hdr.recordIds || [];

            // If no record id in the CDC, nothing to check
            if (!ids.length) return;

            const op = hdr.changeType;
            if (!op || !['CREATE', 'UPDATE', 'DELETE', 'UNDELETE'].includes(op))
                return;

            const changed = hdr.changedFields || [];
            const parentLookups = [
                'ProFin__Insured_Person__c',
                'ProFin__Potential__c',
                'ProFin__Lead__c'
            ];
            const parentLookupChanged = parentLookups.some((f) =>
                changed.includes(f)
            );
            const policyId = ids[0];
            const currentIds = this._getCurrentPolicyIds();
            const isCurrentlyListed = currentIds.has(policyId);
            const needRefresh = await shouldRefresh({
                policyId: policyId,
                currentParentId: this.recordId
            });
            if (
                needRefresh ||
                (parentLookupChanged && isCurrentlyListed) ||
                (op === 'DELETE' && isCurrentlyListed)
            ) {
                const nocache = Date.now();
                clearTimeout(this._cdcTimer);
                this._cdcTimer = setTimeout(
                    () => this.fetchPolicies(nocache),
                    600
                );
            }
        } catch (e) {
            console.error(
                'CDC refresh error:',
                e?.message || e,
                e?.stack || ''
            );
        }
    }

    async loadPicklistValues(objectName, fieldApiName) {
        try {
            const result = await getPicklistOptions({
                sObjectApiName: objectName,
                fieldApiName: fieldApiName
            });

            this.actionRecommendationOptions = result.map((opt) => ({
                label: opt.label,
                value: opt.value
            }));
        } catch (error) {
            console.error('Error loading picklist options:', error);
        }
    }

    async loadSourcePicklistLabels() {
        try {
            const [lifeResult, elemResult] = await Promise.all([
                getPicklistOptions({
                    sObjectApiName: 'ProFin__Life_Policy__c',
                    fieldApiName: 'ProFin__Source__c'
                }),
                getPicklistOptions({
                    sObjectApiName: 'ProFin__Elementary_Policy__c',
                    fieldApiName: 'ProFin__Policy_Source__c'
                })
            ]);
            const map = {};
            lifeResult.forEach((opt) => {
                map[opt.value] = opt.label;
            });
            elemResult.forEach((opt) => {
                if (!map[opt.value]) {
                    map[opt.value] = opt.label;
                }
            });
            this.sourcePicklistLabelMap = map;
        } catch (error) {
            console.error('Error loading source picklist labels:', error);
        } finally {
            this.sourceLabelsReady = true;
            this.checkFieldConfigsReadyAndFetch();
        }
    }

    setDirectionBasedOnLang() {
        const userLang = document.documentElement.getAttribute('lang');
        this.directionClass = ['ar', 'he'].includes(userLang.substring(0, 2))
            ? 'rtl'
            : 'ltr';
        this.isHebrew = this.directionClass === 'rtl' ? true : false;
    }

    isValidRecordId() {
        return (
            this.recordId &&
            typeof this.recordId === 'string' &&
            this.recordId.trim().length > 0
        );
    }

    closeModal() {
        this.createProductFormData = {};
        this.policyRecordTypePicked = false;
        this.selectedProductName = '';
        this.selectedProductType = '';
        this.selectedCarrier = '';
        this.openModal = false;
    }

    @wire(getObjectInfo, { objectApiName: LIFE_POLICY_OBJECT })
    lifeObjectInfo({ data, error }) {
        if (data) {
            this.lifeFieldLabels = {
                lifePolicyLabel: data.label,
                policyType: data.fields.ProFin__Type__c.label
            };

            // Build a label Map from all unique life policy fields across all column sets
            const allLifeFields = new Set([
                ...LIFE_SAVINGS_COLUMNS,
                ...LIFE_INSURANCE_COLUMNS,
                ...LIFE_UNIVERSAL_COLUMNS,
                ...Object.values(LIFE_COLUMNS_OVERRIDE).flat()
            ]);
            this._lifeFieldLabelMap = new Map(
                [...allLifeFields].map((fieldApiName) => [
                    fieldApiName,
                    data.fields[fieldApiName]?.label || fieldApiName
                ])
            );
            this.checkFieldConfigsReadyAndFetch();
        } else if (error) {
            // this.showToast(labelError, `Error fetching life info - ${error.body?.message || error.message || 'Unknown error'}`, 'error');
            console.log('Raw error:', JSON.parse(JSON.stringify(error)));

            // Then extract the real message if available
            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';

            console.error('Error fetching life info:', message);
            this.showToast(
                labelError,
                `Error fetching life info ${message}`,
                'error'
            );
        }
    }

    @wire(getObjectInfo, { objectApiName: ELEMENTARY_POLICY_OBJECT })
    elementaryObjectInfo({ data, error }) {
        if (data) {
            this.elementaryFieldLabels = {
                elementaryPolicyLabel: data.label, // Custom label if needed
                policyType:
                    this.directionClass === 'rtl' ? 'סוג מוצר' : 'Policy Type'
            };

            // Build a label Map from all unique elementary policy fields across all column sets
            const allElementaryFields = new Set([
                ...ELEMENTARY_COLUMNS,
                ...Object.values(ELEMENTARY_COLUMNS_OVERRIDE).flat()
            ]);
            this._elementaryFieldLabelMap = new Map(
                [...allElementaryFields].map((fieldApiName) => [
                    fieldApiName,
                    data.fields[fieldApiName]?.label || fieldApiName
                ])
            );
            this.checkFieldConfigsReadyAndFetch();
        } else if (error) {
            console.log('Raw error:', JSON.parse(JSON.stringify(error)));

            // Then extract the real message if available
            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';

            console.error('Error elementary life info:', message);
            this.showToast(
                labelError,
                `Error fetching elementary info ${message}`,
                'error'
            );
        }
    }

    @wire(getRecordTypes, { objectName: 'ProFin__Offer__c' })
    setOfferRecordTypes({ data, error }) {
        if (data) {
            this.offerRecordTypeOptions = data.map((recordType) => ({
                ...recordType,
                label: recordType?.Name,
                value: recordType?.Id
            }));
        } else {
            this.showToast(
                labelError,
                `Error fetching offer record types ${error}`,
                'error'
            );
        }
    }

    get policySourceLabel() {
        return this.isHebrew ? 'מקור פוליסה' : 'Policy source';
    }

    get policyStatusLabel() {
        return this.isHebrew ? 'סטטוס פוליסה' : 'Policy status';
    }

    get policiesTableClass() {
        return `slds-table slds-table_cell-buffer portfolio-table ${this.directionClass}`;
    }

    get reportButtonClass() {
        return `action-btn action-btn--neutral${this.isGeneratingReport ? ' action-btn--loading' : ''}`;
    }

    get operationsTableClass() {
        return `slds-table slds-table_cell-buffer operation-table ${this.directionClass}`;
    }

    get formProcessesTableClass() {
        return `slds-table slds-table_cell-buffer form-processes-table ${this.directionClass}`;
    }

    handleSuccessServiceRequest() {
        if (this.selectedPolicies.length === 1) {
            const selectedPolicy = this.selectedPolicies[0];
            const isElementaryPolicy = selectedPolicy.type === 'Elementary';
            if (isElementaryPolicy) {
                this.showToast(labelError, 'לא זמין עבור אלמנטרי', 'error');
                return;
            }
            this.flowApiName =
                'ProFin__Life_Policy_New_Policy_Operation_Screen_Flow';

            this.flowInputs = [
                {
                    name: 'recordId',
                    type: 'String',
                    value: selectedPolicy.Id
                }
            ];

            this.showFlow = true;
        } else {
            this.showToast(labelError, labelErrorOnlyOnePolicy, 'error');
        }
    }

    checkFieldConfigsReadyAndFetch() {
        if (
            this._lifeFieldLabelMap &&
            this._elementaryFieldLabelMap &&
            this.sourceLabelsReady
        ) {
            this.fetchPolicies();
            this.fetchOperations();
            this.fetchFormProcesses();
        }
    }

    handleOpportunityOpenModal() {
        if (this.selectedPolicies.length > 0) {
            this.openModal = 'createOpportunity';
        } else {
            this.showToast(labelError, labelErrorSelectLeastOnePolicy, 'error');
        }
    }

    handleAddRecommendationModel() {
        if (this.selectedPolicies.length > 0) {
            this.openModal = 'addRecommendation';
        } else {
            this.showToast(labelError, labelErrorSelectLeastOnePolicy, 'error');
        }
    }

    handleRecommendationChange(event) {
        const { name, value } = event.target;
        if (name === 'actionRecommendation') {
            this.selectedActionRecommendation = value;
        } else if (name === 'recommendationText') {
            this.recommendationText = value;
        }
    }

    async handleRecommendationFinish() {
        if (!this.recommendationText.trim()) {
            this.showToast('שגיאה', 'נא למלא את שדה ההמלצה', 'error');
            return;
        }

        try {
            const ids = this.selectedPolicies.map((p) => p.Id);

            await updatePolicies({
                policyIds: ids,
                fieldApiName: 'ProFin__Agent_Recommendations__c',
                value: this.recommendationText
            });

            await updatePolicies({
                policyIds: ids,
                fieldApiName: 'ProFin__Action_Recommendation__c',
                value: this.selectedActionRecommendation
            });

            this.showToast('Success', 'ההמלצה נוספה בהצלחה', 'success');
            this.closeModal();
        } catch (error) {
            this.showToast(
                'שגיאה',
                error.body?.message || error.message,
                'error'
            );
        } finally {
            this.selectedActionRecommendation = '';
            this.recommendationText = '';
        }
    }

    handleSuccessOffer(event) {
        const offerId = event.detail.id;
        const selectedPolicyIds = this.selectedPolicies.map(
            (policy) => policy.Id
        );

        this.updateSelectedPolicies(
            offerId,
            selectedPolicyIds,
            this.recordId,
            this.selectedOfferRecordTypeId,
            this.selectedActionType
        );
    }

    updateSelectedPolicies(
        offerId,
        selectedPolicyIds,
        recordId,
        selectedOfferRecordTypeId,
        selectedActionType
    ) {
        updatePoliciesOffers({
            offerId: offerId,
            policyIds: selectedPolicyIds,
            recordId: recordId,
            selectedRecordTypeId: selectedOfferRecordTypeId,
            selectedActionType: selectedActionType
        })
            .then(() => {
                this.closeModal();
                this.showToast(
                    labelSuccess,
                    labelSuccessOfferAndPolicies,
                    'success'
                );
            })
            .catch((error) => {
                this.closeModal();
                this.showToast(
                    labelError,
                    labelErrorFailedUpdatePolicy,
                    'error'
                );
                console.log('error: ', error);
            });
    }

    formatFieldValue(fieldApiName, value, policy = null) {
        if (
            (value === null || value === undefined) &&
            !['ProFin__Investment_Routes__r', 'ProFin__Has_Loan__c'].includes(
                fieldApiName
            )
        ) {
            return value;
        }

        const SOURCE_FIELDS = new Set([
            'ProFin__Source__c',
            'ProFin__Policy_Source__c'
        ]);
        if (SOURCE_FIELDS.has(fieldApiName) && value != null) {
            return this.sourcePicklistLabelMap[value] || value;
        }

        // Status fields: Apex returns raw API values ('1', '2', etc.); map to user-locale labels for display
        if (fieldApiName === 'ProFin__Policy_Status__c' && value != null) {
            const label = this.lifePolicyStatusLabelMap[value] || value;
            const statusClass =
                value === ACTIVE_POLICY_STATUS_RAW
                    ? 'status-active'
                    : 'status-other';
            return { isStatus: true, label, statusClass };
        }
        if (fieldApiName === 'ProFin__Status__c' && value != null) {
            const label = this.elementaryStatusLabelMap[value] || value;
            const statusClass =
                value === ACTIVE_POLICY_STATUS_RAW
                    ? 'status-active'
                    : 'status-other';
            return { isStatus: true, label, statusClass };
        }

        const CURRENCY_WITH_SIGN_FIELDS = new Set([
            'ProFin__Total_Accumulation__c',
            'ProFin__Annual_Deposit_Total__c',
            'ProFin__Policy_Salary__c',
            'ProFin__Total_Last_Deposit_Amount__c',
            'ProFin__Insurance_Amount__c',
            'ProFin__Cover_Amount__c'
        ]);

        const PERCENT_FIELDS = new Set([
            'ProFin__Total_Management_Fee_Rate_from_Savings__c',
            'ProFin__Total_Management_Fee_Rate_from_Deposits__c'
        ]);

        const DATE_FIELDS = new Set([
            'ProFin__Data_Validity_Date__c',
            'ProFin__Effective_Date__c',
            'ProFin__First_Joining_Date__c',
            'ProFin__Payout_Liquidity_Date__c'
        ]);

        const OBJECT_FIELDS = new Set(['ProFin__Investment_Routes__r']);

        const BOOLEAN_FIELDS = new Set(['ProFin__Has_Loan__c']);

        if (fieldApiName === 'ProFin__Policy_Coverages__r') {
            const rawArr = Array.isArray(value)
                ? value
                : value?.records || [];
            const names = rawArr.map((c) => c.Name).filter(Boolean);
            const count = names.length;
            if (count === 0) return null;
            return {
                label: `${count} ${
                    count === 1
                        ? this.isHebrew
                            ? 'כיסוי'
                            : 'coverage'
                        : this.isHebrew
                          ? 'כיסויים'
                          : 'coverages'
                }`,
                tooltip: names.join('\n')
            };
        }

        if (OBJECT_FIELDS.has(fieldApiName)) {
            const records = value || [];
            const uniqueMap = new Map();
            records.forEach((child) => {
                if (child && child.ProFin__Investment_Plan_Code__c) {
                    const code = child.ProFin__Investment_Plan_Code__c;

                    if (!uniqueMap.has(code)) {
                        uniqueMap.set(
                            code,
                            child.ProFin__Track_Name__c || child.Name
                        );
                    }
                }
            });
            const items = Array.from(uniqueMap.values()); // unique track names

            const count = items.length;

            return {
                label: `${count} ${
                    count === 1
                        ? !this.isHebrew
                            ? 'route'
                            : 'מסלול'
                        : !this.isHebrew
                          ? 'routes'
                          : 'מסלולים'
                }`,
                tooltip: items.join('\n| ')
            };
        }

        if (CURRENCY_WITH_SIGN_FIELDS.has(fieldApiName)) {
            return `₪${Number(value).toLocaleString('en-US')}`;
        }

        if (PERCENT_FIELDS.has(fieldApiName)) {
            // const percentValue = Number(value) * 10;
            const percentValue = Number(value);
            return `${parseFloat(percentValue.toFixed(3))}%`;
        }

        // Handle date fields (YYYY-MM-DD or ISO → DD/MM/YYYY)
        if (DATE_FIELDS.has(fieldApiName)) {
            try {
                const dateObj = new Date(value);
                if (!isNaN(dateObj.getTime())) {
                    const day = String(dateObj.getDate()).padStart(2, '0');
                    const month = String(dateObj.getMonth() + 1).padStart(
                        2,
                        '0'
                    );
                    const year = dateObj.getFullYear();
                    return `${day}-${month}-${year}`;
                }
            } catch (e) {
                console.warn(`Invalid date for ${fieldApiName}:`, value, e);
            }
            return value;
        }

        // ✅ Boolean / Checkbox fields
        if (BOOLEAN_FIELDS.has(fieldApiName)) {
            const isTrue = Boolean(value);
            const label = isTrue
                ? !this.isHebrew
                    ? 'Yes'
                    : 'כן'
                : !this.isHebrew
                  ? 'No'
                  : 'לא';

            let tooltip = null;

            if (fieldApiName === 'ProFin__Has_Loan__c' && isTrue) {
                const totalLoan = policy.ProFin__Loans__r?.reduce(
                    (sum, loan) =>
                        sum + (parseFloat(loan?.ProFin__Loan_Amount__c) || 0),
                    0
                );
                if (totalLoan) {
                    tooltip = `${!this.isHebrew ? 'Loan Amount' : 'סכום הלוואה'}: ₪${totalLoan.toLocaleString('en-US')}`;
                }
            }
            return { label, tooltip }; // always object for booleans
        }
        return String(value);
    }

    _getLifeColumns(recordTypeDevName) {
        if (LIFE_COLUMNS_OVERRIDE[recordTypeDevName]) {
            return LIFE_COLUMNS_OVERRIDE[recordTypeDevName];
        }
        const category = LIFE_RECORD_TYPE_CATEGORY[recordTypeDevName];
        if (!category) {
            console.warn(
                `[financePortfolioAnalysis] Unknown life record type "${recordTypeDevName}" — using universal columns`
            );
        }
        return LIFE_CATEGORY_COLUMNS[category] || LIFE_UNIVERSAL_COLUMNS;
    }

    _getElementaryColumns(recordTypeDevName) {
        return (
            ELEMENTARY_COLUMNS_OVERRIDE[recordTypeDevName] || ELEMENTARY_COLUMNS
        );
    }

    getIconName(recordTypeDevName) {
        const iconMap = {
            Education_Fund: 'utility:education',
            Investment_Portfolio: 'utility:metrics',
            Savings_Plan: 'utility:moneybag',
            Executive_Insurance: 'utility:cases',
            Risk: 'utility:shield',
            Investment_Provident_Fund: 'utility:moneybag',
            Mortgage_Risk: 'utility:home',
            Pension_Fund: 'utility:fallback',
            Prat: 'utility:metrics',
            Provident_Funds: 'utility:moneybag',
            Collateralized_Risk: 'utility:shield',
            Fund_Consolidation: 'utility:merge',
            Life_Insurance: 'utility:favorite',
            Loss_of_Working_Capacity: 'utility:favorite',
            Health: 'utility:favorite',
            Cancer_Compensation: 'utility:favorite',
            Health_Critical_Illness_Insurance: 'utility:favorite',
            Critical_Illness_Insurance: 'utility:favorite',
            Insurance_Umbrella: 'utility:shield',
            Long_Term_Care_Insurance: 'utility:favorite',
            Personal_Accident_Insurance: 'utility:shield',
            Service_Letters: 'utility:email',
            Business: 'utility:company',
            Business_Third_Party: 'utility:company',
            Comprehensive_Only: 'utility:tracker',
            Contents_Only: 'utility:home',
            Contractors: 'utility:company',
            Employers_Liability: 'utility:groups',
            Mandatory_and_Comprehensive: 'utility:tracker',
            Mandatory_and_Third_Party: 'utility:tracker',
            Mandatory_Only: 'utility:tracker',
            Mandatory_with_Rider: 'utility:tracker',
            Office: 'utility:company',
            Policy: 'utility:assignment',
            Professional_Liability: 'utility:badge',
            Structure_and_Contents: 'utility:home',
            Structure_Only: 'utility:home',
            Structure_with_Mortgage: 'utility:home',
            Third_Party_Only: 'utility:tracker',
            Workshops: 'utility:company'
        };
        return iconMap[recordTypeDevName] || 'utility:collection_variable';
    }

    async fetchPolicies(nocache = null) {
        this.isContact = this.recordId.startsWith('003');
        this.isMainLoading = true;
        await this.fetchLifePolicies(null, nocache);
        await this.fetchElementaryPolicies(nocache);
        this.isMainLoading = false;
    }

    async fetchLifePolicies(policiesMap = null, nocache) {
        if (!this._lifeFieldLabelMap) {
            console.warn('Field configs not ready yet.');
            return;
        }
        try {
            if (
                !policiesMap ||
                (typeof policiesMap === 'object' &&
                    Object.keys(policiesMap).length === 0)
            ) {
                policiesMap = await getLifePoliciesGroupedByType({
                    recordId: this.recordId,
                    isContact: this.isContact,
                    userId: this.userId,
                    nocache
                });
            }

            // Extract status picklist label map (raw value → user-locale label) from Apex metadata
            if (policiesMap.__statusLabels) {
                this.lifePolicyStatusLabelMap = {
                    ...policiesMap.__statusLabels
                };
            }

            const LINKABLE_FIELDS = new Set([
                'ProFin__Sell_Rep__c',
                'ProFin__Carrier__c',
                'ProFin__Policy_Number__c',
                'RecordType'
            ]);

            const TOOLTIP_FIELDS = new Set([
                'ProFin__Has_Loan__c',
                'ProFin__Investment_Routes__r',
                'ProFin__Policy_Coverages__r'
            ]);

            this.lifeGroupedPolicies = Object.entries(policiesMap)
                .filter(([key]) => !key.startsWith('__')) // skip metadata keys like __statusLabels
                .map(([recordTypeDevName, groupData]) => {
                    let recordTypeLabel = groupData.label;
                    if (recordTypeLabel.includes('Unknown')) {
                        recordTypeLabel = this.isHebrew
                            ? 'ללא סוג'
                            : recordTypeLabel;
                    }
                    const policies = groupData.policies;
                    const needGrandTotal =
                        this.haveGrandTotalRecordTypes.has(recordTypeDevName);
                    const fields = this._getLifeColumns(recordTypeDevName);
                    const columns = fields.map((fieldApiName) => ({
                        apiName: fieldApiName,
                        label: fieldApiName.includes('Investment_Routes__r')
                            ? this.isHebrew
                                ? 'מסלולי השקעות'
                                : 'Investment Routes'
                            : fieldApiName.includes('Policy_Coverages__r')
                              ? this.isHebrew
                                  ? 'כיסויים'
                                  : 'Coverages'
                            : fieldApiName === 'ProFin__Insurance_Amount__c'
                              ? this.isHebrew
                                  ? 'סכום הביטוח'
                                  : 'Insurance Amount'
                              : this._lifeFieldLabelMap?.get(fieldApiName) ||
                                fieldApiName
                    }));
                    const agentRecColIdx = columns.findIndex(
                        (c) => c.apiName === 'ProFin__Agent_Recommendations__c'
                    );
                    columns.splice(
                        agentRecColIdx >= 0
                            ? agentRecColIdx + 1
                            : columns.length,
                        0,
                        {
                            apiName: 'Insight_Recommendation',
                            label: this.isHebrew ? 'תובנות' : 'Insights'
                        }
                    );
                    const sumFieldApiName = 'ProFin__Total_Accumulation__c';
                    const sumPremiumFieldApiName = 'ProFin__Premium__c';
                    // sum all values under that field in the group
                    const totalAccumulationSum = groupData.policies.reduce(
                        (sum, p) => {
                            // parseFloat handles numeric and string numeric
                            const val = parseFloat(p[sumFieldApiName]) || 0;
                            return sum + val;
                        },
                        0
                    );

                    const totalPremiumSum = groupData.policies.reduce(
                        (sum, p) => {
                            const val =
                                parseFloat(p[sumPremiumFieldApiName]) || 0;
                            return sum + val;
                        },
                        0
                    );
                    const needGrandPremiumTotal = totalPremiumSum > 0;

                    return {
                        recordType: recordTypeLabel,
                        recordTypeDevName, // optional: if you want to access it in template
                        iconName: this.getIconName(recordTypeDevName),
                        columns,
                        policies: policies.map((policy) => {
                            const values = fields.map((fieldApiName) => {
                                let value = policy[fieldApiName];
                                let url = null;
                                let tooltip = false;
                                let isStatus = false;
                                let statusLabel = '';
                                let statusClass = '';

                                value = this.formatFieldValue(
                                    fieldApiName,
                                    value,
                                    policy
                                );

                                if (value && value.isStatus) {
                                    isStatus = true;
                                    statusLabel = value.label;
                                    statusClass = value.statusClass;
                                    value = value.label;
                                }

                                // Check if the field is linkable and set URL
                                if (
                                    LINKABLE_FIELDS.has(fieldApiName) &&
                                    value
                                ) {
                                    url =
                                        fieldApiName ===
                                        'ProFin__Policy_Number__c'
                                            ? `/lightning/r/${policy.Id}/view`
                                            : `/lightning/r/${value}/view`;

                                    // Special case: clean Policy Number to digits only
                                    if (
                                        fieldApiName ===
                                        'ProFin__Policy_Number__c'
                                    ) {
                                        let digitsOnly = String(value).replace(
                                            /\D/g,
                                            ''
                                        );
                                        if (!digitsOnly) {
                                            // No digits → set placeholder
                                            value = this.isHebrew
                                                ? 'ללא מספר מוצר'
                                                : 'No Policy Number';
                                        } else {
                                            value = digitsOnly;
                                        }
                                    }

                                    // Replace value with related Name if available
                                    if (
                                        fieldApiName === 'ProFin__Sell_Rep__c'
                                    ) {
                                        value =
                                            policy.ProFin__Sell_Rep__r?.Name ||
                                            value;
                                    } else if (
                                        fieldApiName === 'ProFin__Carrier__c'
                                    ) {
                                        value =
                                            policy.ProFin__Carrier__r?.Name ||
                                            value;
                                    } else if (fieldApiName === 'RecordType') {
                                        value =
                                            policy.RecordType?.Name || value;
                                    }
                                    // format again in case the linked value needs formatting
                                    const formattedAgain =
                                        this.formatFieldValue(
                                            fieldApiName,
                                            value
                                        );
                                    if (
                                        formattedAgain &&
                                        formattedAgain.isStatus
                                    ) {
                                        isStatus = true;
                                        statusLabel = formattedAgain.label;
                                        statusClass =
                                            formattedAgain.statusClass;
                                        value = formattedAgain.label;
                                    } else {
                                        value = formattedAgain;
                                    }
                                }
                                if (TOOLTIP_FIELDS.has(fieldApiName) && value != null) {
                                    tooltip = true;
                                }

                                let isCarrier = false;
                                let carrierLogoUrl = null;
                                let carrierName = null;
                                if (fieldApiName === 'ProFin__Carrier__c') {
                                    isCarrier = true;
                                    carrierName =
                                        policy.ProFin__Carrier__r?.Name || null;
                                    const logoRes =
                                        policy.ProFin__Carrier__r
                                            ?.ProFin__Logo_Static_Resource_Name__c;
                                    carrierLogoUrl = logoRes
                                        ? `/resource/${logoRes}`
                                        : null;
                                }

                                const isAgentRecommendation =
                                    fieldApiName ===
                                    'ProFin__Agent_Recommendations__c';
                                if (isAgentRecommendation && !value) {
                                    value = this.isHebrew
                                        ? 'אין המלצה'
                                        : 'No recommendation';
                                }

                                const isHoverColumn =
                                    isCarrier || isAgentRecommendation;
                                return {
                                    apiName: fieldApiName,
                                    value,
                                    url,
                                    tooltip,
                                    isStatus,
                                    statusLabel,
                                    statusClass,
                                    isCarrier,
                                    hasCarrierLogo: !!carrierLogoUrl,
                                    carrierLogoUrl,
                                    carrierName,
                                    isAgentRecommendation,
                                    hasRecommendationValue:
                                        isAgentRecommendation &&
                                        !!policy.ProFin__Agent_Recommendations__c,
                                    emptyLabel: isAgentRecommendation
                                        ? this.isHebrew
                                            ? 'אין המלצה'
                                            : 'No recommendation'
                                        : '',
                                    hoverTitle: isHoverColumn
                                        ? typeof value === 'string'
                                            ? value
                                            : carrierName || ''
                                        : null
                                };
                            });

                            const policyInsights = policy.ProFin__Insights__r;
                            const insightRecords = (
                                Array.isArray(policyInsights)
                                    ? policyInsights
                                    : policyInsights?.records || []
                            )
                                .map((r, idx) => ({
                                    id: r.Id,
                                    label:
                                        r.Name ||
                                        (this.isHebrew
                                            ? `תובנה ${idx + 1}`
                                            : `Insight ${idx + 1}`),
                                    text: r.ProFin__Recommendation__c || ''
                                }))
                                .filter((item) => item.text);
                            const hasInsightValue = insightRecords.length > 0;

                            const insertAfterIdx = values.findIndex(
                                (v) =>
                                    v.apiName ===
                                    'ProFin__Agent_Recommendations__c'
                            );
                            values.splice(
                                insertAfterIdx >= 0
                                    ? insertAfterIdx + 1
                                    : values.length,
                                0,
                                {
                                    apiName: 'Insight_Recommendation',
                                    isInsight: true,
                                    hasInsightValue,
                                    insightRecords,
                                    emptyLabel: this.isHebrew
                                        ? 'אין תובנות'
                                        : 'No insights',
                                    hoverTitle: null
                                }
                            );

                            return {
                                ...policy,
                                values: values,
                                carrierName: policy.ProFin__Carrier__r?.Name,
                                carrierUrl: policy.ProFin__Carrier__c
                                    ? `/lightning/r/${policy.ProFin__Carrier__c}/view`
                                    : '',
                                policyUrl: `/lightning/r/${policy.Id}/view`,
                                agentUrl: policy.ProFin__Sell_Rep__c
                                    ? `/lightning/r/${policy.ProFin__Sell_Rep__c}/view`
                                    : '',
                                agentName: policy.ProFin__Agent__r?.Name
                            };
                        }),
                        totalAccumulationSum,
                        totalPremiumSum,
                        needGrandTotal: needGrandTotal,
                        needGrandPremiumTotal: needGrandPremiumTotal
                    };
                });
        } catch (error) {
            console.error('Error message:', error?.message);
            console.error('Error stack:', error?.stack);

            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';
            console.error('Error fetching life info:', message);
            this.showToast(
                labelError,
                `Error fetching life policies ${message}`,
                'error'
            );
        }
    }

    async fetchElementaryPolicies(nocache) {
        if (!this._elementaryFieldLabelMap) {
            console.warn('Field configs not ready yet.');
            return;
        }

        try {
            const policiesMap = await getElementaryPoliciesGroupedByType({
                recordId: this.recordId,
                isContact: this.isContact,
                nocache
            });

            // Extract status picklist label map (raw value → user-locale label) from Apex metadata
            if (policiesMap.__statusLabels) {
                this.elementaryStatusLabelMap = {
                    ...policiesMap.__statusLabels
                };
            }

            const LINKABLE_FIELDS = new Set([
                'ProFin__Sell_Rep__c',
                'ProFin__Insurance_Company__c',
                'ProFin__Policy_Number__c'
            ]);

            const TOOLTIP_FIELDS = new Set(['ProFin__Policy_Coverages__r']);

            this.elementaryGroupedPolicies = Object.entries(policiesMap)
                .filter(([key]) => !key.startsWith('__')) // skip metadata keys like __statusLabels
                .map(([recordTypeDevName, groupData]) => {
                    let recordTypeLabel = groupData.label;
                    if (recordTypeLabel.includes('Unknown')) {
                        recordTypeLabel = this.isHebrew
                            ? 'ללא סוג'
                            : recordTypeLabel;
                    }
                    const policies = groupData.policies;

                    const fields =
                        this._getElementaryColumns(recordTypeDevName);
                    const columns = fields.map((fieldApiName) => ({
                        apiName: fieldApiName,
                        label: fieldApiName.includes('Policy_Coverages__r')
                            ? this.isHebrew
                                ? 'כיסויים'
                                : 'Coverages'
                            : fieldApiName === 'ProFin__Insurance_Amount__c'
                              ? this.isHebrew
                                  ? 'סכום הביטוח'
                                  : 'Insurance Amount'
                              : this._elementaryFieldLabelMap?.get(
                                    fieldApiName
                                ) || fieldApiName
                    }));

                    return {
                        recordType: recordTypeLabel,
                        recordTypeDevName, // optional: if you want to access it in template
                        iconName: this.getIconName(recordTypeDevName),
                        columns,
                        policies: policies.map((policy) => {
                            const values = fields.map((fieldApiName) => {
                                let value = policy[fieldApiName];
                                let url = null;
                                let tooltip = false;
                                let isStatus = false;
                                let statusLabel = '';
                                let statusClass = '';

                                value = this.formatFieldValue(
                                    fieldApiName,
                                    value,
                                    policy
                                );

                                if (value && value.isStatus) {
                                    isStatus = true;
                                    statusLabel = value.label;
                                    statusClass = value.statusClass;
                                    value = value.label;
                                }

                                // Check if the field is linkable and set URL
                                if (
                                    LINKABLE_FIELDS.has(fieldApiName) &&
                                    value
                                ) {
                                    url =
                                        fieldApiName ===
                                        'ProFin__Policy_Number__c'
                                            ? `/lightning/r/${policy.Id}/view`
                                            : `/lightning/r/${value}/view`;

                                    // Special case: clean Policy Number to digits only
                                    if (
                                        fieldApiName ===
                                        'ProFin__Policy_Number__c'
                                    ) {
                                        value = String(value).replace(
                                            /\D/g,
                                            ''
                                        ); // keep only digits
                                    }

                                    // Replace value with related Name if available
                                    if (
                                        fieldApiName === 'ProFin__Sell_Rep__c'
                                    ) {
                                        value =
                                            policy.ProFin__Sell_Rep__r?.Name ||
                                            value;
                                    } else if (
                                        fieldApiName ===
                                        'ProFin__Insurance_Company__c'
                                    ) {
                                        value =
                                            policy.ProFin__Insurance_Company__r
                                                ?.Name || value;
                                    }

                                    const formattedAgain =
                                        this.formatFieldValue(
                                            fieldApiName,
                                            value
                                        );
                                    if (
                                        formattedAgain &&
                                        formattedAgain.isStatus
                                    ) {
                                        isStatus = true;
                                        statusLabel = formattedAgain.label;
                                        statusClass =
                                            formattedAgain.statusClass;
                                        value = formattedAgain.label;
                                    } else {
                                        value = formattedAgain;
                                    }
                                }

                                if (TOOLTIP_FIELDS.has(fieldApiName) && value != null) {
                                    tooltip = true;
                                }

                                let isCarrier = false;
                                let carrierLogoUrl = null;
                                let carrierName = null;
                                if (
                                    fieldApiName ===
                                    'ProFin__Insurance_Company__c'
                                ) {
                                    isCarrier = true;
                                    carrierName =
                                        policy.ProFin__Insurance_Company__r
                                            ?.Name || null;
                                    const logoRes =
                                        policy.ProFin__Insurance_Company__r
                                            ?.ProFin__Logo_Static_Resource_Name__c;
                                    carrierLogoUrl = logoRes
                                        ? `/resource/${logoRes}`
                                        : null;
                                }

                                return {
                                    apiName: fieldApiName,
                                    value,
                                    url,
                                    tooltip,
                                    isStatus,
                                    statusLabel,
                                    statusClass,
                                    isCarrier,
                                    hasCarrierLogo: !!carrierLogoUrl,
                                    carrierLogoUrl,
                                    carrierName,
                                    hoverTitle: isCarrier
                                        ? carrierName ||
                                          (typeof value === 'string'
                                              ? value
                                              : null)
                                        : null
                                };
                            });

                            return {
                                ...policy,
                                values
                            };
                        })
                    };
                });
        } catch (error) {
            console.error('Error message:', error?.message);
            console.error('Error stack:', error?.stack);

            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';

            console.error('Error fetching elementary info:', message);
            this.showToast(
                labelError,
                `Error fetching elementary policies ${message}`,
                'error'
            );
        }
    }

    handleFilterChange(event) {
        this.selectedSourceFilter = event.detail.value;
    }

    handleStatusFilterChange(event) {
        this.selectedStatusFilter = event.detail.value;
    }

    handleMonthYearChange(event) {
        this.selectedSnapshotMonth = event.detail.value;
        this.fetchByMonth();
    }

    async fetchByMonth() {
        try {
            if (
                !this.selectedSnapshotMonth ||
                this.selectedSnapshotMonth ===
                    (!this.isHebrew ? 'Current' : 'נוכחי') ||
                this.selectedSnapshotMonth === null
            ) {
                if (this.fetchedByMonth) {
                    this.fetchedByMonth = false;
                    const nocache = Date.now();
                    this.fetchPolicies(nocache);
                }
                return null;
            }
            this.fetchedByMonth = true;
            const allPolicyIds = [];
            (this.lifeGroupedPolicies || []).forEach((group) => {
                (group.policies || []).forEach((policy) => {
                    if (policy.Id) allPolicyIds.push(policy.Id);
                });
            });
            const result = await getPolicyDataByMonth({
                month: this.selectedSnapshotMonth,
                policiesIds: allPolicyIds
            });
            if (
                result &&
                typeof result === 'object' &&
                Object.keys(result).length === 0
            ) {
                this.showToast(
                    labelError,
                    'לא נמצא מידע לאותו חודש ייחוס',
                    'error'
                );
                return null;
            }

            const {
                groupedPolicies: serverGrouped = {},
                loanBypolicyId = {},
                investmentBypolicyId = {}
            } = result || {};

            // Deep-clone so we don't mutate Locker proxied SObjects
            const groupedPolicies = JSON.parse(JSON.stringify(serverGrouped));

            // Enrich each policy with the exact keys you asked for
            Object.values(groupedPolicies).forEach((group) => {
                const policies = group.policies || [];
                for (let i = 0; i < policies.length; i++) {
                    const p = policies[i];
                    const pid = p.Id;
                    // add client-side fields with the same names you want
                    p.ProFin__Loans__r = loanBypolicyId[pid] || [];
                    p.ProFin__Investment_Routes__r =
                        investmentBypolicyId[pid] || [];
                }
            });
            this.fetchLifePolicies(groupedPolicies, null);
            return groupedPolicies;
        } catch (error) {
            console.log('Raw error:', JSON.parse(JSON.stringify(error)));

            // Then extract the real message if available
            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';

            console.error('Error fetching life info:', message);
            this.showToast(
                labelError,
                `Error fetching life info ${message}`,
                'error'
            );
            return null;
        }
    }

    async handleDownloadPortfolio() {
        try {
            this.isGeneratingReport = true;
            const base64Pdf = await getPortfolioPdf({
                recordId: this.recordId,
                isContact: this.isContact
            });
            if (
                !base64Pdf ||
                base64Pdf === '' ||
                base64Pdf === null ||
                base64Pdf === undefined
            ) {
                this.showToast(labelError, `שגיאה בהורדת דוח לקוח`, 'error');
                return;
            }

            // Build a downloadable link for the user (no server save).
            const fileName = `portfolio_${this.recordId}.pdf`;
            const href = 'data:application/pdf;base64,' + base64Pdf;

            const a = document.createElement('a');
            a.href = href;
            a.download = fileName;
            a.style.display = 'none';
            document.body.appendChild(a);
            a.click();
            document.body.removeChild(a);
            this.showToast(
                labelSuccess,
                this.isHebrew
                    ? 'דוח לקוח ירד בהצלחה !'
                    : 'Client Portfolio Successfully Downloaded !',
                'success'
            );
        } catch (error) {
            console.log('Raw error:', JSON.parse(JSON.stringify(error)));
            // Then extract the real message if available
            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';

            console.error('PDF download failed', message);
            this.showToast(
                labelError,
                `Portfolio PDF download failed ${message}`,
                'error'
            );
        } finally {
            this.isGeneratingReport = false;
        }
    }

    // Two-step "send client report" flow behind the menu next to the
    // download button: the Apex side generates the PDF and then delivers
    // it on the chosen channel (email / whatsapp / sms). The LWC just
    // dispatches the channel and surfaces the server's result message.
    async handleSendReport(event) {
        const channel = event.detail.value;
        const channelLabel =
            channel === 'email'
                ? 'אימייל'
                : channel === 'whatsapp'
                  ? 'וואטסאפ'
                  : 'SMS';
        try {
            this.isSendingReport = true;
            this.showToast(
                this.isHebrew ? 'מפיק ושולח...' : 'Sending...',
                `הדוח מופק ונשלח ב${channelLabel}...`,
                'info'
            );
            const result = await sendPortfolioReport({
                recordId: this.recordId,
                isContact: this.isContact,
                channel: channel
            });
            if (result && result.success) {
                this.showToast(
                    labelSuccess,
                    result.message || `הדוח נשלח ב${channelLabel} בהצלחה`,
                    'success'
                );
            } else {
                this.showToast(
                    labelError,
                    (result && result.message) ||
                        `שליחת הדוח ב${channelLabel} נכשלה`,
                    'error'
                );
            }
        } catch (error) {
            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';
            console.error('sendPortfolioReport failed', message);
            this.showToast(
                labelError,
                `שליחת הדוח ב${channelLabel} נכשלה: ${message}`,
                'error'
            );
        } finally {
            this.isSendingReport = false;
        }
    }

    get monthYearOptions() {
        const options = [
            { label: !this.isHebrew ? 'Current' : 'נוכחי', value: '' }
        ];
        const now = new Date();
        for (let i = 0; i < 12; i++) {
            const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
            const mm = String(d.getMonth() + 1).padStart(2, '0');
            const yy = String(d.getFullYear()).slice(-2);
            options.push({ label: `${mm}/${yy}`, value: `${mm}/${yy}` });
        }
        return options;
    }

    get grandTotalAccumulationSum() {
        let total = 0;
        if (this.filteredLifeGroupedPolicies) {
            total += this.filteredLifeGroupedPolicies.reduce(
                (sum, group) => sum + (group.totalAccumulationSum || 0),
                0
            );
        }
        if (this.filteredElementaryGroupedPolicies) {
            total += this.filteredElementaryGroupedPolicies.reduce(
                (sum, group) => sum + (group.totalAccumulationSum || 0),
                0
            );
        }
        return total;
    }

    get legendHighlightText() {
        return this.isHebrew
            ? 'מוצרים השייכים לסוכנות מסומנים בצבע זה'
            : 'Products belonging to the agency are marked in this color';
    }

    get showHighlightLegend() {
        const hasHighlightedRow = (groups) =>
            groups?.some((g) =>
                g.policies?.some((p) =>
                    p.rowClass?.includes('row-pre-consultation-highlight')
                )
            );
        return (
            hasHighlightedRow(this.filteredLifeGroupedPolicies) ||
            hasHighlightedRow(this.filteredElementaryGroupedPolicies)
        );
    }

    get statusFilterOptions() {
        return [
            { label: this.isHebrew ? 'פעיל' : 'Active', value: 'Active' },
            { label: this.isHebrew ? 'הכל' : 'All', value: 'All' }
        ];
    }

    get filteredLifeGroupedPolicies() {
        const allowedSources = SOURCE_FILTER_MAP[this.selectedSourceFilter];
        const activeOnly = this.selectedStatusFilter === 'Active';
        const highlightPreConsultation =
            this.selectedSourceFilter === 'Pre-consultation' ||
            this.selectedSourceFilter === 'All';

        const tagPolicy = (p) => {
            const shouldGlow =
                highlightPreConsultation &&
                !PRE_CONSULTATION_SOURCES.has(p.ProFin__Source__c);
            return {
                ...p,
                dropdownOpen: this._openDropdownPolicyId === p.Id,
                rowClass: shouldGlow
                    ? 'slds-hint-parent row-pre-consultation-highlight'
                    : 'slds-hint-parent'
            };
        };

        if (!allowedSources && !activeOnly) {
            return this.lifeGroupedPolicies
                .filter((group) => group.policies.length > 0)
                .map((group) => ({
                    ...group,
                    policies: group.policies.map(tagPolicy)
                }));
        }
        const filtered = [];
        for (const group of this.lifeGroupedPolicies) {
            const policies = group.policies
                .filter(
                    (p) =>
                        (!allowedSources ||
                            allowedSources.includes(p.ProFin__Source__c)) &&
                        (!activeOnly ||
                            p.ProFin__Policy_Status__c ===
                                ACTIVE_POLICY_STATUS_RAW)
                )
                .map(tagPolicy);
            if (!policies.length) continue;
            const totalAccumulationSum = policies.reduce(
                (sum, p) =>
                    sum + (parseFloat(p.ProFin__Total_Accumulation__c) || 0),
                0
            );
            const totalPremiumSum = policies.reduce(
                (sum, p) => sum + (parseFloat(p.ProFin__Premium__c) || 0),
                0
            );
            filtered.push({
                ...group,
                policies,
                totalAccumulationSum,
                totalPremiumSum,
                needGrandPremiumTotal: totalPremiumSum > 0
            });
        }
        return filtered;
    }

    get filteredElementaryGroupedPolicies() {
        const allowedSources = SOURCE_FILTER_MAP[this.selectedSourceFilter];
        const activeOnly = this.selectedStatusFilter === 'Active';
        const highlightPreConsultation =
            this.selectedSourceFilter === 'Pre-consultation' ||
            this.selectedSourceFilter === 'All';

        const tagPolicy = (p) => {
            const shouldGlow =
                highlightPreConsultation &&
                !PRE_CONSULTATION_SOURCES.has(p.ProFin__Policy_Source__c);
            return {
                ...p,
                dropdownOpen: this._openDropdownPolicyId === p.Id,
                rowClass: shouldGlow
                    ? 'slds-hint-parent row-pre-consultation-highlight'
                    : 'slds-hint-parent'
            };
        };

        if (!allowedSources && !activeOnly) {
            return this.elementaryGroupedPolicies
                .filter((group) => group.policies.length > 0)
                .map((group) => ({
                    ...group,
                    policies: group.policies.map(tagPolicy)
                }));
        }
        const filtered = [];
        for (const group of this.elementaryGroupedPolicies) {
            const policies = group.policies
                .filter(
                    (p) =>
                        (!allowedSources ||
                            allowedSources.includes(
                                p.ProFin__Policy_Source__c
                            )) &&
                        (!activeOnly ||
                            p.ProFin__Status__c === ACTIVE_POLICY_STATUS_RAW)
                )
                .map(tagPolicy);
            if (!policies.length) continue;
            filtered.push({ ...group, policies });
        }
        return filtered;
    }

    get hasPolicies() {
        return (
            this.filteredLifeGroupedPolicies.length > 0 ||
            this.filteredElementaryGroupedPolicies.length > 0
        );
    }

    get isCreateOpportunityModalOpen() {
        return this.openModal === 'createOpportunity';
    }

    get isAddRecommendationModalOpen() {
        return this.openModal === 'addRecommendation';
    }

    get isCalculatorModalOpen() {
        return this.openModal === 'calculator';
    }

    get isCalculateNewProductModalOpen() {
        return this.openModal === 'calculateNewProduct';
    }

    get isFormIframeModalOpen() {
        return this.openModal === 'formIframe';
    }

    get firstPolicy() {
        return this.selectedPolicies.length > 0
            ? this.selectedPolicies[0]
            : null;
    }

    get policiesMap() {
        const map = new Map();
        // Add all Life policies currently displayed
        this.lifeGroupedPolicies.forEach((group) => {
            group.policies.forEach((p) => map.set(p.Id, p));
        });
        // Add all Elementary policies currently displayed
        this.elementaryGroupedPolicies.forEach((group) => {
            group.policies.forEach((p) => map.set(p.Id, p));
        });
        return map;
    }

    handleCustomDropdownToggle(event) {
        event.stopPropagation();
        const policyId = event.currentTarget.dataset.policyId;
        if (this._openDropdownPolicyId === policyId) {
            this._openDropdownPolicyId = null;
            return;
        }
        this._openDropdownPolicyId = policyId;

        // Position the fixed dropdown below the trigger after render
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        Promise.resolve().then(() => {
            const trigger = event.currentTarget;
            const menu = this.template.querySelector(
                `.custom-dropdown-menu[data-policy-id="${policyId}"]`
            );
            if (!trigger || !menu) return;
            const rect = trigger.getBoundingClientRect();
            const isRtl = this.directionClass === 'rtl';
            // Detect actual zoom by comparing logical vs physical pixel size
            const zoom =
                trigger.offsetWidth > 0 ? rect.width / trigger.offsetWidth : 1;
            menu.style.position = 'fixed';
            menu.style.top = (rect.bottom + 4) / zoom + 'px';
            if (isRtl) {
                menu.style.right =
                    (window.innerWidth - rect.right) / zoom + 'px';
                menu.style.left = 'auto';
            } else {
                menu.style.left = rect.left / zoom + 'px';
                menu.style.right = 'auto';
            }
        });
    }

    handleCustomDropdownSelect(event) {
        event.stopPropagation();
        event.preventDefault();
        const selectedAction = event.currentTarget.dataset.value;
        const policyId = event.currentTarget.dataset.policyId;
        this._openDropdownPolicyId = null;

        const policy = this.policiesMap.get(policyId);
        if (!policy) {
            this.showToast(labelError, 'Policy not found', 'error');
            return;
        }

        this.selectedPolicies = [policy];

        if (selectedAction === 'addAction') {
            this.selectedOperationType = '';
            this.openModal = 'calculator';
        } else if (selectedAction === 'addRecommendation') {
            this.openModal = 'addRecommendation';
        } else if (selectedAction === 'createOpportunity') {
            this.handleOpportunityOpenModal();
        } else if (selectedAction === 'createServiceRequest') {
            this.handleSuccessServiceRequest();
        }
    }

    handleDropdownClickOutside = (event) => {
        if (!event.target.closest('.custom-action-pill')) {
            this._openDropdownPolicyId = null;
        }
    };

    handleDropdownCloseOnScroll = () => {
        if (this._openDropdownPolicyId) {
            this._openDropdownPolicyId = null;
        }
    };

    handleRowAddRecommendation(event) {
        const policyId = event.currentTarget.dataset.policyId;
        const policy = this.policiesMap.get(policyId);

        if (!policy) {
            this.showToast(labelError, 'Policy not found', 'error');
            return;
        }

        this.selectedPolicies = [policy];
        this.openModal = 'addRecommendation';
    }

    handleCalculateNewProductOpenModal() {
        this.selectedOperationType = 'add';
        this.openModal = 'calculateNewProduct';
    }

    handleOperationCheckboxChange(event) {
        const operationId = event.target.dataset.id;
        if (event.target.checked) {
            if (!this.selectedOperationIds.includes(operationId)) {
                this.selectedOperationIds = [
                    ...this.selectedOperationIds,
                    operationId
                ];
            }
        } else {
            this.selectedOperationIds = this.selectedOperationIds.filter(
                (id) => id !== operationId
            );
        }
        // Keep operations[i].isSelected in sync so the bound checkbox UI
        // reflects the current selection across re-renders.
        this.operations = this.operations.map((op) => ({
            ...op,
            isSelected: this.selectedOperationIds.includes(op.Id)
        }));
    }

    handleOfferActionTypeChange(event) {
        this.selectedActionType = event.detail.value;
    }

    handleOfferRecordTypeChange(event) {
        this.selectedOfferRecordTypeId = event.detail.value;
    }

    // TODO: Remove this method - outdated business logic. Checkboxes replaced by dropdown menu actions.
    handlePolicyCheckboxChange(event) {
        const policyId = event.target.dataset.id;
        const isChecked = event.target.checked;
        // Combine all policies into one array
        const allPolicies = [
            ...this.lifeGroupedPolicies.flatMap((group) => group.policies),
            ...this.elementaryGroupedPolicies.flatMap((group) => group.policies)
        ];

        if (isChecked) {
            const selectedPolicy = allPolicies.find(
                (policy) => policy.Id === policyId
            );
            if (selectedPolicy) {
                // Avoid duplicates in selectedPolicies
                if (
                    !this.selectedPolicies.some(
                        (policy) => policy.Id === policyId
                    )
                ) {
                    this.selectedPolicies = [
                        ...this.selectedPolicies,
                        selectedPolicy
                    ];
                }
            }
        } else {
            this.selectedPolicies = this.selectedPolicies.filter(
                (policy) => policy.Id !== policyId
            );
        }
    }

    async fetchOperations(nocache = null) {
        try {
            this.isMainLoading = true;
            const data =
                nocache === null
                    ? await getOperationsForPolicies({
                          recordId: this.recordId,
                          isContact: this.isContact
                      })
                    : await getOperationsForPolicies({
                          recordId: this.recordId,
                          isContact: this.isContact,
                          nocache: nocache
                      });

            if (data) {
                this.operations = data.map((op) => {
                    const policy = op.ProFin__Life_Policy__r;
                    const policyTypeLabel = policy?.RecordType?.Name;
                    const policyNumber = policy?.ProFin__Policy_Number__c;
                    const opTypeLabel = op.ProFin__Operation_Type__c;
                    const displayName =
                        policyTypeLabel && policyNumber
                            ? `${opTypeLabel} - ${policyTypeLabel} - ${policyNumber}`
                            : opTypeLabel;
                    return {
                        ...op,
                        Name: displayName,
                        operationUrl: `/lightning/r/${op.Id}/view`,
                        policyUrl: `/lightning/r/${op.ProFin__Life_Policy__c}/view`,
                        policyName: policyTypeLabel,
                        isSelected: false
                    };
                });
            } else {
                this.operations = [];
            }
            // Clear stale checkbox selections from previous renders.
            this.selectedOperationIds = [];
            this.isMainLoading = false;
        } catch (error) {
            console.error('Error fetching operations:', error);
            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';
            this.showToast(
                'Error',
                `Error fetching operations ${message}`,
                'error'
            );
        }
        this.isMainLoading = false;
    }

    get hasOperations() {
        return Array.isArray(this.operations) && this.operations.length > 0;
    }

    async fetchFormProcesses() {
        try {
            const data = await getFormProcessesForContact({
                contactId: this.recordId
            });
            this.formProcesses = (data || []).map((fp) => {
                const op = fp.ProFin__Operation__r || fp.Operation__r;
                const policy = op?.ProFin__Life_Policy__r || op?.Life_Policy__r;
                const opTypeLabel =
                    op?.ProFin__Operation_Type__c || op?.Operation_Type__c;
                const policyTypeLabel = policy?.RecordType?.Name;
                const policyNumber =
                    policy?.ProFin__Policy_Number__c ||
                    policy?.Policy_Number__c;
                const operationName =
                    policyTypeLabel && policyNumber
                        ? `${opTypeLabel} - ${policyTypeLabel} - ${policyNumber}`
                        : opTypeLabel;
                return {
                    ...fp,
                    formUrl: fp.ProFin__Form_URL__c || fp.Form_URL__c,
                    statusLabel: fp.ProFin__Status__c || fp.Status__c,
                    errorMessage:
                        fp.ProFin__Error_Message__c || fp.Error_Message__c,
                    statusClass: this.getFormProcessStatusClass(fp),
                    operationName: operationName,
                    hasFormUrl: !!(fp.ProFin__Form_URL__c || fp.Form_URL__c),
                    hasError: (fp.ProFin__Status__c || fp.Status__c) === 'Error'
                };
            });
        } catch (error) {
            console.error('Error fetching form processes:', error);
            this.formProcesses = [];
        }
    }

    get hasFormProcesses() {
        return (
            Array.isArray(this.formProcesses) && this.formProcesses.length > 0
        );
    }

    handleConfirmOperation() {
        // Fire Apex to call external API and update status
        if (!this.selectedOperationIds.length) {
            this.showToast(
                labelError,
                'Please select at least one operation.',
                'warning'
            );
            return;
        }
        // Multi-operation Fill Forms is not yet supported.
        if (this.selectedOperationIds.length > 1) {
            this.showToast(
                labelError,
                this.isHebrew
                    ? 'מילוי טפסים למספר פעולות יחד עדיין לא נתמך. אנא בחר פעולה אחת.'
                    : 'Multi-operation Fill Forms is not yet supported. Please select a single operation.',
                'warning'
            );
            return;
        }
        const operationId = this.selectedOperationIds[0];
        this.template
            .querySelector('c-forms-handler')
            .startProcess(operationId);
    }

    /**
     * Handle forms completion event
     */
    handleFormsComplete(event) {
        console.log(
            '[FinancePortfolio] Forms completed successfully',
            event.detail
        );

        // Refresh operations to show updated status
        this.fetchOperations();
        this.fetchFormProcesses();

        // Open the form in iframe modal
        if (event.detail?.formUrl) {
            this.formIframeUrl = event.detail.formUrl;
            this.openModal = 'formIframe';
        }

        // Show success toast
        this.showToast('הצלחה', 'הטופס נוצר בהצלחה', 'success');
    }

    /**
     * Handle forms error event
     */
    handleFormsError(event) {
        console.log('[FinancePortfolio] Forms error', event.detail);

        // Show error toast
        this.showToast(
            'שגיאה',
            event.detail?.message || 'אירעה שגיאה ביצירת הטופס',
            'error'
        );
    }

    /**
     * Handle forms abort event
     */
    handleFormsAbort(event) {
        console.log('[FinancePortfolio] Forms aborted by user', event.detail);

        // Show info toast
        this.showToast('מידע', 'התהליך בוטל על ידי המשתמש', 'info');
    }

    handleFillFormRow(event) {
        const operationId = event.currentTarget.dataset.operationId;
        // Behave like "check this row + click the bulk Fill Forms button" so
        // there is one canonical path that future multi-op support can extend.
        this.selectedOperationIds = [operationId];
        this.operations = this.operations.map((op) => ({
            ...op,
            isSelected: op.Id === operationId
        }));
        this.handleConfirmOperation();
    }

    async handleDeleteOperation(event) {
        const operationId = event.currentTarget.dataset.operationId;

        if (!operationId) {
            this.showToast(labelError, 'Operation ID not found', 'error');
            return;
        }

        const confirmMessage = this.isHebrew
            ? 'האם אתה בטוח שברצונך למחוק את הפעולה?'
            : 'Are you sure you want to delete this operation?';

        const result = await LightningConfirm.open({
            message: confirmMessage,
            variant: 'header',
            label: this.isHebrew ? 'אישור מחיקה' : 'Confirm Delete',
            theme: 'warning'
        });
        if (!result) {
            return;
        }

        try {
            this.isMainLoading = true;

            await deleteFormOperation({ operationId: operationId });

            // Remove from operations array
            this.operations = this.operations.filter(
                (op) => op.Id !== operationId
            );

            // Remove from selected if it was selected
            this.selectedOperationIds = this.selectedOperationIds.filter(
                (id) => id !== operationId
            );

            this.showToast(
                labelSuccess,
                this.isHebrew
                    ? 'הפעולה נמחקה בהצלחה'
                    : 'Operation deleted successfully',
                'success'
            );
        } catch (error) {
            console.error('Error deleting operation:', error);
            const message =
                error?.body?.message || error?.message || 'Unknown error';
            this.showToast(
                labelError,
                this.isHebrew
                    ? `שגיאה במחיקת הפעולה: ${message}`
                    : `Error deleting operation: ${message}`,
                'error'
            );
        } finally {
            this.isMainLoading = false;
        }
    }

    async handleDeleteFormProcess(event) {
        const formProcessId = event.currentTarget.dataset.formProcessId;

        if (!formProcessId) {
            this.showToast(labelError, 'Form Process ID not found', 'error');
            return;
        }

        const confirmMessage = this.isHebrew
            ? 'האם אתה בטוח שברצונך למחוק את תהליך הטופס?'
            : 'Are you sure you want to delete this form process?';

        const result = await LightningConfirm.open({
            message: confirmMessage,
            variant: 'header',
            label: this.isHebrew ? 'אישור מחיקה' : 'Confirm Delete',
            theme: 'warning'
        });
        if (!result) {
            return;
        }

        try {
            this.isMainLoading = true;

            await deleteFormProcess({ formProcessId: formProcessId });

            // Remove from formProcesses array
            this.formProcesses = this.formProcesses.filter(
                (fp) => fp.Id !== formProcessId
            );

            this.showToast(
                labelSuccess,
                this.isHebrew
                    ? 'תהליך הטופס נמחק בהצלחה'
                    : 'Form process deleted successfully',
                'success'
            );
        } catch (error) {
            console.error('Error deleting form process:', error);
            const message =
                error?.body?.message || error?.message || 'Unknown error';
            this.showToast(
                labelError,
                this.isHebrew
                    ? `שגיאה במחיקת תהליך הטופס: ${message}`
                    : `Error deleting form process: ${message}`,
                'error'
            );
        } finally {
            this.isMainLoading = false;
        }
    }

    confirmOperation(operationId) {
        // For now, show a toast (later call Apex):
        this.showToast(
            'Info',
            `Will confirm action with Id: ${operationId}`,
            'info'
        );
        // TODO: Implement Apex call to confirm!
        // After success: refresh actions list
    }

    handleOpenFormUrl(event) {
        const url = event.currentTarget.dataset.url;
        if (url) {
            this.formIframeUrl = url;
            this.openModal = 'formIframe';
        }
    }

    handleCloseFormIframe() {
        this.openModal = null;
        this.formIframeUrl = null;
    }

    getFormProcessStatusClass(fp) {
        const status = fp.ProFin__Status__c || fp.Status__c;
        switch (status) {
            case 'Completed':
                return 'slds-text-color_success';
            case 'Error':
                return 'slds-text-color_error';
            default:
                return '';
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
}