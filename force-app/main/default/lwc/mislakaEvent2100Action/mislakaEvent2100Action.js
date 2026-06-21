import { LightningElement, track, wire } from 'lwc';
import send2100Event from '@salesforce/apex/MislakaController.send2100Event';
import getAllCarriers from '@salesforce/apex/MislakaController.getAllCarriers';
import isMislakaAuthorized from '@salesforce/apex/UserHelper.isMislakaAuthorized';

const STATE = {
    SELECT: 'select',
    PROCESSING: 'processing',
    SUCCESS: 'success',
    ERROR: 'error'
};

const PAGE_SIZE = 5;

export default class MislakaEvent2100Action extends LightningElement {
    @track currentState = STATE.SELECT;
    @track selectedVats = new Set();
    @track errorMessage = '';
    @track carrierList = [];
    @track searchTerm = '';
    @track visibleCount = PAGE_SIZE;
    @track isAuthorized = false;
    @track authChecked = false;

    connectedCallback() {
        isMislakaAuthorized()
            .then((result) => {
                this.isAuthorized = result;
                this.authChecked = true;
            })
            .catch(() => {
                this.isAuthorized = false;
                this.authChecked = true;
            });
    }

    get isNotAuthorized() {
        return this.authChecked && !this.isAuthorized;
    }

    @wire(getAllCarriers)
    wiredCarriers({ data, error }) {
        if (data) {
            this.carrierList = data.map((c) => ({
                label: c.Name,
                value: c.ProFin__Vat_Number__c
            }));
        } else if (error) {
            this.errorMessage = 'שגיאה בטעינת רשימת היצרנים';
        }
    }

    get filteredCarriers() {
        if (!this.searchTerm) return this.carrierList;
        const term = this.searchTerm.toLowerCase();
        return this.carrierList.filter((c) =>
            c.label.toLowerCase().includes(term)
        );
    }

    get carriers() {
        return this.filteredCarriers.slice(0, this.visibleCount).map((c) => ({
            ...c,
            selected: this.selectedVats.has(c.value),
            className:
                'carrier-chip' +
                (this.selectedVats.has(c.value) ? ' carrier-chip-selected' : '')
        }));
    }

    get hasMore() {
        return this.visibleCount < this.filteredCarriers.length;
    }

    get loadMoreLabel() {
        const remaining = this.filteredCarriers.length - this.visibleCount;
        return `טען עוד (${remaining})`;
    }

    get isSelectState() {
        return this.currentState === STATE.SELECT && this.isAuthorized;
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

    get isSubmitDisabled() {
        return this.selectedVats.size === 0;
    }

    get selectedCount() {
        const count = this.selectedVats.size;
        if (count === 0) return '';
        if (count === this.carrierList.length) return 'הכל נבחר';
        return `${count} נבחרו`;
    }

    get allSelected() {
        return (
            this.carrierList.length > 0 &&
            this.selectedVats.size === this.carrierList.length
        );
    }

    get selectAllIcon() {
        return this.allSelected
            ? 'utility:close'
            : 'utility:multi_select_checkbox';
    }

    get selectAllLabel() {
        return this.allSelected ? 'בטל הכל' : 'בחר הכל';
    }

    get selectedCarrierNames() {
        return this.carrierList
            .filter((c) => this.selectedVats.has(c.value))
            .map((c) => c.label)
            .join(', ');
    }

    get totalCarrierCount() {
        return this.carrierList.length;
    }

    handleSearch(event) {
        this.searchTerm = event.target.value;
        this.visibleCount = PAGE_SIZE;
    }

    handleLoadMore() {
        this.visibleCount += PAGE_SIZE;
    }

    handleCarrierToggle(event) {
        const vat = event.currentTarget.dataset.vat;
        const newSet = new Set(this.selectedVats);
        if (newSet.has(vat)) {
            newSet.delete(vat);
        } else {
            newSet.add(vat);
        }
        this.selectedVats = newSet;
    }

    handleSelectAll() {
        if (this.allSelected) {
            this.selectedVats = new Set();
        } else {
            this.selectedVats = new Set(this.carrierList.map((c) => c.value));
        }
    }

    _isSubmitting = false;

    async handleSubmit() {
        if (this.isSubmitDisabled || this._isSubmitting) return;
        this._isSubmitting = true;

        this.currentState = STATE.PROCESSING;

        try {
            await send2100Event({
                vatNumbers: Array.from(this.selectedVats)
            });
            this.currentState = STATE.SUCCESS;
        } catch (error) {
            this.errorMessage = this._parseError(error);
            this.currentState = STATE.ERROR;
        } finally {
            this._isSubmitting = false;
        }
    }

    handleRetry() {
        this.currentState = STATE.SELECT;
    }

    handleReset() {
        this.currentState = STATE.SELECT;
        this.selectedVats = new Set();
        this.errorMessage = '';
        this.searchTerm = '';
        this.visibleCount = PAGE_SIZE;
    }

    handleClose() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    _parseError(error) {
        if (error.body && error.body.message) {
            const msg = error.body.message;
            if (msg.includes('INVALID_SESSION_ID'))
                return 'פג תוקף ההתחברות. אנא רענן את הדף ונסה שוב.';
            if (msg.includes('INSUFFICIENT_ACCESS'))
                return 'אין לך הרשאות מספיקות לביצוע פעולה זו.';
            if (msg.includes('LIMIT_EXCEEDED'))
                return 'חריגה ממגבלות המערכת. נסה שוב מאוחר יותר.';
            return msg;
        }
        if (error.message) return error.message;
        return 'אירעה שגיאה לא צפויה. אנא נסה שוב.';
    }
}