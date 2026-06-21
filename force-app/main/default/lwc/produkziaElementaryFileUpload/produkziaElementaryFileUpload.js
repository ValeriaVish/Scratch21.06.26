import { LightningElement, track, wire } from 'lwc';
import userId from '@salesforce/user/Id';
import uploadFile from '@salesforce/apex/ElementaryFileUploadController.uploadFile';
import getAgencies from '@salesforce/apex/LifeFileUploadController.getAgencies';
import getActiveUsers from '@salesforce/apex/LifeFileUploadController.getActiveUsers';

// ⚠️ WORKAROUND — QUICK FIX, NOT THE REAL SOLUTION. Needs proper handling.
// This is a hardcoded carrier list whose `value` is a VAT number that must
// stay in sync with TWO independent things: the SF carrier Account's
// Vat_Number__c (so the upload resolves the right חברה-לביטוח Account) AND the
// elementary-parser's VAT_TO_COMPANY_CODE routing table (so the file is parsed
// by the right company parser). Those two diverge for some carriers — e.g.
// ביטוח חקלאי below: 520027558 is the parser routing VAT but has NO SF Account
// (the real Account VAT is 570003152), so it relies on a brittle VAT-alias
// band-aid in PoliciesBatchProcessorService to map across. Ayalon/Migdal were
// previously pointed at their pension VATs here and mis-stamped policies.
// PROPER FIX (TODO): source carriers from a single source of truth (e.g. query
// the carrier Accounts, or have the Lambda own carrier identity by company
// code) instead of hardcoding VATs that silently rot and must satisfy two
// masters at once.
const CARRIERS = [
    { label: 'איילון', value: '520030677' },
    { label: 'ביטוח חקלאי', value: '520027558' },
    { label: 'הכשרה', value: '520042177' },
    { label: 'הפניקס', value: '520023185' },
    { label: 'הראל', value: '520004078' },
    { label: 'כלל', value: '520024647' },
    { label: 'מגדל', value: '520004896' },
    { label: 'מנורה', value: '520042540' },
    { label: 'שומרה', value: '510015951' },
    { label: 'שירביט', value: '512904608' },
    { label: 'שלמה', value: '513879189' }
];

const STATE = {
    UPLOAD: 'upload',
    PROCESSING: 'processing',
    SUCCESS: 'success',
    ERROR: 'error'
};

export default class ProdukziaElementaryFileUpload extends LightningElement {
    @track currentState = STATE.UPLOAD;
    @track selectedCarrier = '';
    @track uploadedFileName = '';
    @track contentDocumentIds = [];
    @track showOptionalFields = false;
    @track errorMessage = '';
    @track processingMessage = 'הקובץ נשלח לשרת העיבוד, אנא המתן...';

    selectedOwnerId = '';
    selectedProfitCenterId = '';
    selectedSellRepId = '';
    currentUserId = userId;

    get carrierOptions() {
        return [{ label: '-- בחר חברה --', value: '' }, ...CARRIERS];
    }

    get acceptedFormats() {
        return ['.zip', '.txt', '.exe'];
    }

    get isUploadState() {
        return this.currentState === STATE.UPLOAD;
    }
    get isProcessingState() {
        return this.currentState === STATE.PROCESSING;
    }
    get isSuccessState() {
        return this.currentState === STATE.SUCCESS;
    }
    get isErrorState() {
        return this.currentState === STATE.ERROR;
    }

    get hasNoFile() {
        return this.contentDocumentIds.length === 0;
    }

    get isSubmitDisabled() {
        return !this.selectedCarrier || this.contentDocumentIds.length === 0;
    }

    get submitHint() {
        if (!this.selectedCarrier && this.contentDocumentIds.length === 0) {
            return 'יש לבחור חברת ביטוח ולהעלות קובץ';
        }
        if (!this.selectedCarrier) return 'יש לבחור חברת ביטוח';
        return 'יש להעלות קובץ';
    }

    get optionalIcon() {
        return this.showOptionalFields
            ? 'utility:chevronup'
            : 'utility:chevrondown';
    }

    @track agencyOptions = [];
    @track userOptions = [];

    @wire(getAgencies)
    wiredAgencies({ data }) {
        if (data)
            this.agencyOptions = [
                { label: '-- בחר מרכז רווח --', value: '' },
                ...data
            ];
    }

    @wire(getActiveUsers)
    wiredUsers({ data }) {
        if (data)
            this.userOptions = [{ label: '-- בחר --', value: '' }, ...data];
    }

    handleCarrierChange(event) {
        this.selectedCarrier = event.detail.value;
    }

    handleUploadFinished(event) {
        const files = event.detail.files;
        if (files && files.length > 0) {
            this.uploadedFileName = files[0].name;
            this.contentDocumentIds = [files[0].documentId];
        }
    }

    handleRemoveFile() {
        this.uploadedFileName = '';
        this.contentDocumentIds = [];
    }

    toggleOptionalFields() {
        this.showOptionalFields = !this.showOptionalFields;
    }
    handleProfitCenterChange(event) {
        this.selectedProfitCenterId = event.detail.value;
    }
    handleOwnerChange(event) {
        this.selectedOwnerId = event.detail.value;
    }
    handleSellRepChange(event) {
        this.selectedSellRepId = event.detail.value;
    }

    async handleSubmit() {
        if (this.isSubmitDisabled) return;

        this.currentState = STATE.PROCESSING;
        this.processingMessage = 'הקובץ נשלח לשרת העיבוד, אנא המתן...';

        const selected = CARRIERS.find((c) => c.value === this.selectedCarrier);
        const selectedCarrierName = selected ? selected.label : '';

        try {
            await uploadFile({
                contentDocumentIds: this.contentDocumentIds,
                selectedCarrierVAT: this.selectedCarrier,
                selectedCarrierName,
                selectedOwnerId: this.selectedOwnerId,
                selectedProfitCenterId: this.selectedProfitCenterId,
                selectedSellRepId: this.selectedSellRepId
            });
            this.currentState = STATE.SUCCESS;
        } catch (error) {
            console.error(
                '[Elementary Upload] error object:',
                JSON.stringify(error),
                error
            );
            this.errorMessage = this._parseError(error);
            this.currentState = STATE.ERROR;
        }
    }

    handleRetry() {
        this.currentState = STATE.UPLOAD;
    }

    handleReset() {
        this.currentState = STATE.UPLOAD;
        this.selectedCarrier = '';
        this.uploadedFileName = '';
        this.contentDocumentIds = [];
        this.selectedOwnerId = '';
        this.selectedProfitCenterId = '';
        this.selectedSellRepId = '';
        this.showOptionalFields = false;
        this.errorMessage = '';
    }

    _parseError(error) {
        const msg =
            (error.body && (error.body.message || error.body.exceptionType)) ||
            error.message ||
            (error.body && JSON.stringify(error.body)) ||
            JSON.stringify(error);
        if (!msg || msg === '{}') return 'אירעה שגיאה לא צפויה. אנא נסה שוב.';
        if (msg.includes('INVALID_SESSION_ID'))
            return 'פג תוקף ההתחברות. אנא רענן את הדף ונסה שוב.';
        if (msg.includes('INSUFFICIENT_ACCESS'))
            return 'אין לך הרשאות מספיקות לביצוע פעולה זו.';
        if (msg.includes('STRING_TOO_LONG'))
            return 'הקובץ מכיל נתונים גדולים מדי. נסה לפצל את הקובץ.';
        if (msg.includes('LIMIT_EXCEEDED'))
            return 'חריגה ממגבלות המערכת. נסה שוב מאוחר יותר.';
        if (msg.includes('File upload failed'))
            return 'שגיאה בהעלאת הקובץ לשרת. בדוק שהקובץ תקין ונסה שוב.';
        if (msg.includes('CPU time limit') || msg.includes('Too many SOQL'))
            return 'חריגה ממגבלות Apex. אנא נסה שוב.';
        return msg;
    }
}