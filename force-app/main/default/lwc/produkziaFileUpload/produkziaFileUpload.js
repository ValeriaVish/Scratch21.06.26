import { LightningElement, track, wire } from 'lwc';
import userId from '@salesforce/user/Id';
import uploadFile from '@salesforce/apex/LifeFileUploadController.uploadFile';
import getAgencies from '@salesforce/apex/LifeFileUploadController.getAgencies';
import getActiveUsers from '@salesforce/apex/LifeFileUploadController.getActiveUsers';

const CARRIERS = [
    { label: 'איילון', value: '513741017' },
    { label: 'הכשרה', value: '520042177' },
    { label: 'הראל', value: '520004078' },
    { label: 'כלל בריאות', value: '520024647' },
    { label: 'כלל חיים', value: '512244146' },
    { label: 'מגדל', value: '512237744' },
    { label: 'מנורה', value: '520042540' },
    { label: 'פניקס', value: '520023185' }
];

// Harel and Hachshara split a production export across two files: an
// RP/SP file (clients + policies) and an RB/SB file (covers only). The
// Lambda parser needs both to produce useful staging — uploading just
// RB or SB on its own makes it fail with "no clients file". Block the
// submit here so the user packages RP+RB (or SP+SB) into one ZIP before
// hitting send.
const HAREL_VAT = '520004078';
const HACHSHARA_VAT = '520042177';
const COVERS_ONLY_VATS = new Set([HAREL_VAT, HACHSHARA_VAT]);
const COVERS_ONLY_FILENAME = /^(RB|SB)/i;

const STATE = {
    UPLOAD: 'upload',
    PROCESSING: 'processing',
    SUCCESS: 'success',
    ERROR: 'error'
};

export default class ProdukziaFileUpload extends LightningElement {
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
        return (
            !this.selectedCarrier ||
            this.contentDocumentIds.length === 0 ||
            this.isCoversOnlyHarelUpload
        );
    }

    get isCoversOnlyHarelUpload() {
        if (!COVERS_ONLY_VATS.has(this.selectedCarrier)) return false;
        if (!this.uploadedFileName) return false;
        return COVERS_ONLY_FILENAME.test(this.uploadedFileName);
    }

    get submitHint() {
        if (this.isCoversOnlyHarelUpload) {
            return 'קובץ RB/SB מכיל כיסויים בלבד — יש לארוז אותו יחד עם קובץ RP/SP מתאים ב-ZIP אחד ולהעלות שוב';
        }
        if (!this.selectedCarrier && this.contentDocumentIds.length === 0) {
            return 'יש לבחור חברת ביטוח ולהעלות קובץ';
        }
        if (!this.selectedCarrier) {
            return 'יש לבחור חברת ביטוח';
        }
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
        if (error.body && error.body.message) {
            const msg = error.body.message;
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
            return msg;
        }
        if (error.message) return error.message;
        return 'אירעה שגיאה לא צפויה. אנא נסה שוב.';
    }
}