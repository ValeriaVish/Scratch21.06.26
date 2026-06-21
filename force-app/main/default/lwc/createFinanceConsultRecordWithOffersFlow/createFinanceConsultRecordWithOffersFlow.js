import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getProfitCenters from '@salesforce/apex/CreateLeadLwcController.getProfitCenters';
import getOfferRecordTypes from '@salesforce/apex/CreateLeadLwcController.getOfferRecordTypes';
import checkDuplicates from '@salesforce/apex/CreateLeadLwcController.checkDuplicates';
import createLead from '@salesforce/apex/CreateLeadLwcController.createLead';
import createOffersForExisting from '@salesforce/apex/CreateLeadLwcController.createOffersForExisting';

const STEP = {
    FORM: 'form',
    DUPLICATES: 'duplicates',
    PROCESSING: 'processing',
    SUCCESS: 'success',
    ERROR: 'error'
};

export default class CreateFinanceConsultRecordWithOffersFlow extends NavigationMixin(
    LightningElement
) {
    @track currentStep = STEP.FORM;

    // Form fields
    firstName = '';
    lastName = '';
    phone = '';
    email = '';
    nationalId = '';
    birthDate = null;
    issueDate = null;
    profitCenterId = '';
    createOffers = false;

    // Lookups
    @track profitCenterOptions = [];

    // Offers
    @track offerTypes = [];
    @track selectedOfferIds = [];

    // Duplicates
    @track duplicates = [];
    duplicateChoice = 'new';
    selectedExistingId = '';

    // State
    errorMessage = '';
    createdRecordId = '';

    @wire(getProfitCenters)
    wiredProfitCenters({ data }) {
        if (data) {
            this.profitCenterOptions = [
                { label: '-- בחר מרכז רווח --', value: '' },
                ...data
            ];
        }
    }

    @wire(getOfferRecordTypes)
    wiredOfferTypes({ data }) {
        if (data) {
            this.offerTypes = data.map((rt) => ({ ...rt, selected: false }));
        }
    }

    // Step checks
    get isFormStep() {
        return this.currentStep === STEP.FORM;
    }
    get isDuplicatesStep() {
        return this.currentStep === STEP.DUPLICATES;
    }
    get isProcessingStep() {
        return this.currentStep === STEP.PROCESSING;
    }
    get isSuccessStep() {
        return this.currentStep === STEP.SUCCESS;
    }
    get isErrorStep() {
        return this.currentStep === STEP.ERROR;
    }

    get isSubmitDisabled() {
        return (
            !this.firstName ||
            !this.lastName ||
            !this.phone ||
            !this.email ||
            !this.profitCenterId
        );
    }

    get submitHint() {
        const missing = [];
        if (!this.firstName) missing.push('שם פרטי');
        if (!this.lastName) missing.push('שם משפחה');
        if (!this.phone) missing.push('טלפון');
        if (!this.email) missing.push('אימייל');
        if (!this.profitCenterId) missing.push('מרכז רווח');
        return missing.length ? 'חסר: ' + missing.join(', ') : '';
    }

    get hasDuplicates() {
        return this.duplicates.length > 0;
    }
    get isChoiceNew() {
        return this.duplicateChoice === 'new';
    }
    get isChoiceExisting() {
        return this.duplicateChoice === 'existing';
    }

    get isDuplicateSubmitDisabled() {
        if (this.duplicateChoice === 'existing' && !this.selectedExistingId)
            return true;
        if (this.createOffers && this.selectedOfferIds.length === 0)
            return true;
        return false;
    }

    get showOffersSection() {
        return this.createOffers;
    }
    get selectedOffersCount() {
        return this.selectedOfferIds.length;
    }

    // Handlers
    handleFirstName(e) {
        this.firstName = e.target.value;
    }
    handleLastName(e) {
        this.lastName = e.target.value;
    }
    handlePhone(e) {
        this.phone = e.target.value;
    }
    handleEmail(e) {
        this.email = e.target.value;
    }
    handleNationalId(e) {
        this.nationalId = e.target.value;
    }
    handleBirthDate(e) {
        this.birthDate = e.target.value;
    }
    handleIssueDate(e) {
        this.issueDate = e.target.value;
    }
    handleProfitCenter(e) {
        this.profitCenterId = e.detail.value;
    }
    handleCreateOffers(e) {
        this.createOffers = e.target.checked;
    }

    handleOfferToggle(e) {
        const id = e.currentTarget.dataset.id;
        if (this.selectedOfferIds.includes(id)) {
            this.selectedOfferIds = this.selectedOfferIds.filter(
                (i) => i !== id
            );
        } else {
            this.selectedOfferIds = [...this.selectedOfferIds, id];
        }
    }

    isOfferSelected(id) {
        return this.selectedOfferIds.includes(id);
    }

    get offersWithSelection() {
        return this.offerTypes.map((ot) => ({
            ...ot,
            selected: this.selectedOfferIds.includes(ot.id),
            rowClass: this.selectedOfferIds.includes(ot.id)
                ? 'offer-row selected'
                : 'offer-row'
        }));
    }

    handleDuplicateChoice(e) {
        this.duplicateChoice = e.target.value;
        if (this.duplicateChoice === 'new') this.selectedExistingId = '';
    }

    handleSelectExisting(e) {
        this.selectedExistingId = e.currentTarget.dataset.id;
    }

    // Submit form
    async handleSubmit() {
        if (this.isSubmitDisabled) return;

        this.currentStep = STEP.PROCESSING;

        try {
            const dupes = await checkDuplicates({ phone: this.phone });
            if (dupes && dupes.length > 0) {
                this.duplicates = dupes;
                this.currentStep = STEP.DUPLICATES;
                return;
            }
            await this.doCreateLead();
        } catch (error) {
            this.errorMessage = error.body
                ? error.body.message
                : error.message || 'שגיאה לא צפויה';
            this.currentStep = STEP.ERROR;
        }
    }

    // Submit from duplicates screen
    async handleDuplicateSubmit() {
        this.currentStep = STEP.PROCESSING;
        try {
            if (this.duplicateChoice === 'new') {
                await this.doCreateLead();
            } else {
                if (this.createOffers && this.selectedOfferIds.length > 0) {
                    const result = await createOffersForExisting({
                        financeConsultId: this.selectedExistingId,
                        firstName: this.firstName,
                        lastName: this.lastName,
                        phone: this.phone,
                        email: this.email,
                        offerRecordTypeIds: this.selectedOfferIds
                    });
                    if (result.success) {
                        this.createdRecordId = result.recordId;
                        this.currentStep = STEP.SUCCESS;
                    } else {
                        this.errorMessage = result.error;
                        this.currentStep = STEP.ERROR;
                    }
                } else {
                    this.createdRecordId = this.selectedExistingId;
                    this.currentStep = STEP.SUCCESS;
                }
            }
        } catch (error) {
            this.errorMessage = error.body
                ? error.body.message
                : error.message || 'שגיאה לא צפויה';
            this.currentStep = STEP.ERROR;
        }
    }

    async doCreateLead() {
        const result = await createLead({
            firstName: this.firstName,
            lastName: this.lastName,
            phone: this.phone,
            email: this.email,
            nationalId: this.nationalId,
            birthDate: this.birthDate,
            issueDate: this.issueDate,
            profitCenterId: this.profitCenterId,
            offerRecordTypeIds: this.createOffers ? this.selectedOfferIds : []
        });

        if (result.success) {
            this.createdRecordId = result.recordId;
            this.currentStep = STEP.SUCCESS;
        } else {
            this.errorMessage = result.error;
            this.currentStep = STEP.ERROR;
        }
    }

    handleNavigateToRecord() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: this.createdRecordId, actionName: 'view' }
        });
        // Close the quick action modal
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleRetry() {
        this.errorMessage = '';
        this.currentStep = STEP.FORM;
    }

    handleReset() {
        this.currentStep = STEP.FORM;
        this.firstName = '';
        this.lastName = '';
        this.phone = '';
        this.email = '';
        this.nationalId = '';
        this.birthDate = null;
        this.issueDate = null;
        this.profitCenterId = '';
        this.createOffers = false;
        this.selectedOfferIds = [];
        this.duplicates = [];
        this.duplicateChoice = 'new';
        this.selectedExistingId = '';
        this.errorMessage = '';
        this.createdRecordId = '';
    }

    handleStatusChange() {
        /* kept for backward compatibility */
    }
}