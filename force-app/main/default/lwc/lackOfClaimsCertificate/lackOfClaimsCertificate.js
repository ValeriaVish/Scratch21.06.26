import { LightningElement, api, wire, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord, getFieldValue, notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
// No ProFin__ prefix — namespace is applied automatically by the packaging tool
import RECORDTYPE_DEVNAME_FIELD from '@salesforce/schema/Offer__c.RecordType.DeveloperName';
import requestLackOfClaims from '@salesforce/apex/LackOfClaimsController.requestLackOfClaims';
import getOfferContactData from '@salesforce/apex/LackOfClaimsController.getOfferContactData';
import getLackOfClaimsFiles from '@salesforce/apex/LackOfClaimsController.getLackOfClaimsFiles';

const FIELDS = [RECORDTYPE_DEVNAME_FIELD];
const POLL_INTERVAL_MS = 15000; // 15 s between file-list refreshes after async submit
const POLL_MAX_TICKS = 12;      // give up after ~3 min (12 × 15 s)

export default class LackOfClaimsCertificate extends NavigationMixin(LightningElement) {
    @api recordId;

    @track isModalOpen = false;
    @track isLoading = false;
    @track isSubmitting = false;
    @track statusMessage = '';
    @track statusVariant = '';
    @track modalError = '';
    @track formData = {
        idNumber: '',
        fullName: '',
        birthDate: '',
        issueDate: '',
        carNumber: ''
    };

    recordTypeDevName;
    _files = [];
    _filesError = null;
    _wiredFilesResult;   // stores the full { data, error } provisioned value for refreshApex
    _pollTimer = null;
    _pollTick = 0;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredOffer({ data, error }) {
        if (data) {
            this.recordTypeDevName = getFieldValue(data, RECORDTYPE_DEVNAME_FIELD);
        } else if (error) {
            console.error('lackOfClaimsCertificate: wiredOffer error', error);
        }
    }

    @wire(getLackOfClaimsFiles, { offerId: '$recordId' })
    wiredFiles(result) {
        this._wiredFilesResult = result;
        const { data, error } = result;
        if (data) {
            this._files = data.map((f) => ({
                ...f,
                formattedDate: new Date(f.createdDate).toLocaleDateString('he-IL')
            }));
            // If polling is active and files appeared, stop polling
            if (this._pollTimer && this._files.length > 0) {
                this._stopPolling();
            }
        } else if (error) {
            this._filesError = error;
        }
    }

    get isCarOffer() {
        return this.recordTypeDevName === 'Car';
    }

    get statusClass() {
        return `slds-var-m-top_small slds-text-body_small status-msg status-msg--${this.statusVariant}`;
    }

    get hasFiles() {
        return this._files && this._files.length > 0;
    }

    get files() {
        return this._files;
    }

    async handleOpenModal() {
        this.modalError = '';
        this.isModalOpen = true;
        try {
            const data = await getOfferContactData({ offerId: this.recordId });
            this.formData = {
                idNumber: data.idNumber || '',
                fullName: data.fullName || '',
                birthDate: data.birthDate || '',
                issueDate: data.issueDate || '',
                carNumber: ''
            };
        } catch (e) {
            // Pre-fill failed — user fills manually
        }
    }

    handleCloseModal() {
        this.isModalOpen = false;
        this.modalError = '';
    }

    handleFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        this.formData = { ...this.formData, [field]: event.detail.value };
    }

    async handleSubmit() {
        this.modalError = '';
        const required = ['idNumber', 'fullName', 'birthDate', 'issueDate', 'carNumber'];
        const missing = required.filter((f) => !this.formData[f]?.trim());
        if (missing.length) {
            this.modalError = 'נא למלא את כל השדות הנדרשים';
            return;
        }
        if (!this.isValidDateFormat(this.formData.birthDate) || !this.isValidDateFormat(this.formData.issueDate)) {
            this.modalError = 'תאריכים חייבים להיות בפורמט DD/MM/YYYY';
            return;
        }

        this.isSubmitting = true;
        this.isModalOpen = false;
        this.isLoading = true;
        this.statusMessage = '';

        try {
            const result = await requestLackOfClaims({
                offerId: this.recordId,
                idNumber: this.formData.idNumber.trim(),
                birthDate: this.formData.birthDate.trim(),
                fullName: this.formData.fullName.trim(),
                issueDate: this.formData.issueDate.trim(),
                carNumber: this.formData.carNumber.trim()
            });

            if (result.success && result.pending) {
                this.statusMessage = 'הבקשה נשלחה בהצלחה — המסמך יישמר בקבצי הרשומה כשיגיע';
                this.statusVariant = 'success';
                this.dispatchEvent(new ShowToastEvent({
                    title: 'הבקשה נשלחה',
                    message: 'עיבוד המסמך החל — יישמר אוטומטית כשיסתיים',
                    variant: 'success'
                }));
                // Poll file list until the background Queueable attaches the PDF
                this._startPolling();
            } else if (result.success) {
                this.statusMessage = `המסמך התקבל ונשמר בהצלחה (${result.fileName})`;
                this.statusVariant = 'success';
                this.dispatchEvent(new ShowToastEvent({
                    title: 'העדר תביעות התקבל',
                    message: 'המסמך נשמר בקבצי הרשומה',
                    variant: 'success'
                }));
                await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
                await refreshApex(this._wiredFilesResult);
            } else {
                this.statusMessage = result.errorMessage || 'הבקשה נכשלה';
                this.statusVariant = 'error';
                this.dispatchEvent(new ShowToastEvent({
                    title: 'שגיאה',
                    message: result.errorMessage || 'הבקשה נכשלה',
                    variant: 'error'
                }));
            }
        } catch (e) {
            const msg = e?.body?.message || e?.message || 'שגיאה לא ידועה';
            this.statusMessage = msg;
            this.statusVariant = 'error';
            this.dispatchEvent(new ShowToastEvent({ title: 'שגיאה', message: msg, variant: 'error' }));
        } finally {
            this.isLoading = false;
            this.isSubmitting = false;
        }
    }

    // eslint-disable-next-line @lwc/lwc/no-async-operation
    _startPolling() {
        this._pollTick = 0;
        this._pollTimer = setInterval(async () => {
            this._pollTick++;
            await refreshApex(this._wiredFilesResult);
            if (this._pollTick >= POLL_MAX_TICKS) {
                this._stopPolling();
            }
        }, POLL_INTERVAL_MS);
    }

    _stopPolling() {
        if (this._pollTimer) {
            clearInterval(this._pollTimer);
            this._pollTimer = null;
        }
    }

    disconnectedCallback() {
        this._stopPolling();
    }

    handlePreviewFile(event) {
        const documentId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'standard__namedPage',
            attributes: { pageName: 'filePreview' },
            state: { selectedRecordId: documentId }
        });
    }

    isValidDateFormat(val) {
        return /^\d{2}\/\d{2}\/\d{4}$/.test(val?.trim());
    }
}