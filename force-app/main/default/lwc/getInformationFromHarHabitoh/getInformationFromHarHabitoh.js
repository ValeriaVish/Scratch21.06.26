import { LightningElement, api, wire, track } from 'lwc';
import { notifyRecordUpdateAvailable, getRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import CONTACT_PHONE_APPROVAL from '@salesforce/schema/Contact.Client_Approved_POA_by_Phone__c';
import FINANCE_PHONE_APPROVAL from '@salesforce/schema/Finance_Consult__c.Client_Approved_POA_by_Phone__c';
import { subscribe, onError } from 'lightning/empApi';
import USER_ID from '@salesforce/user/Id';

import sendDataToHarHabitoh from '@salesforce/apex/HarHabitohController.sendDataToHarHabitoh';
import sendChildInsuranceRequest from '@salesforce/apex/HarHabitohController.sendChildInsuranceRequest';
import checkPowerOfAttorney from '@salesforce/apex/HarHabitohController.checkPowerOfAttorney';
import hasPendingHarHabitohRequest from '@salesforce/apex/HarHabitohController.hasPendingHarHabitohRequest';
import hasPendingChildInsuranceRequest from '@salesforce/apex/HarHabitohController.hasPendingChildInsuranceRequest';
import isPortalUser from '@salesforce/apex/UserHelper.isPortalUser';

import POWEROFATTORNEYMESSAGELABEL from '@salesforce/label/c.Not_Have_Power_Of_Attorney';
import HARHABITUCHEVENTSUCCESSMESSAGE from '@salesforce/label/c.Har_Habituch_Event_Success_Message';
import EXTERNALREQUESTEVENTMESSAGE from '@salesforce/label/c.Externel_Request_Event_Message';

export default class GetInformationFromHarHabitoh extends LightningElement {
    @api recordId;
    @api objectApiName;
    @track isInternalUser = true;

    errorSubscription = {};
    successSubscription = {};

    errorChannelName = '/event/ProFin__Har_Habitoh_Custom_Error__e';
    successChannelName = '/event/ProFin__Har_Habitoh_Success_Response__e';

    isSubscribed = false;
    @track havePWA;
    @track hasPendingRequest = false;
    @track hasPendingChildRequest = false;
    @track powerOfAttorneyMessage = POWEROFATTORNEYMESSAGELABEL;
    _isSending = false;
    _isSendingChild = false;

    // Modal state
    showChildModal = false;
    @track childRows = [];
    _childRowCounter = 0;

    get isContactRecord() {
        return this.objectApiName === 'Contact';
    }

    get isButtonDisabled() {
        return this._isSending || this.hasPendingRequest;
    }
    get sendButtonLabel() {
        if (this.hasPendingRequest) return 'בקשה ממתינה לעיבוד...';
        if (this._isSending) return 'שולח...';
        return 'קבלת מידע מהר הביטוח';
    }

    get isChildButtonDisabled() {
        return this._isSendingChild || this.hasPendingChildRequest;
    }
    get childButtonLabel() {
        if (this.hasPendingChildRequest) return 'בקשת ילד ממתינה...';
        return 'הר ביטוח לילד';
    }

    connectedCallback() {
        isPortalUser({ userId: USER_ID })
            .then((result) => { this.isInternalUser = !result; })
            .catch((error) => { console.error('User type check failed', error); });

        hasPendingHarHabitohRequest({ recordId: this.recordId })
            .then((result) => { this.hasPendingRequest = result; })
            .catch(() => { this.hasPendingRequest = false; });

        if (this.isContactRecord) {
            hasPendingChildInsuranceRequest({ recordId: this.recordId })
                .then((result) => { this.hasPendingChildRequest = result; })
                .catch(() => { this.hasPendingChildRequest = false; });
        }
    }

    _wiredCheckPWA;

    @wire(checkPowerOfAttorney, { recordId: '$recordId' })
    checkPWA(result) {
        this._wiredCheckPWA = result;
        const { error, data } = result;
        if (data) {
            this.havePWA = data.contactPWA ?? data.financePWA;
        } else if (error) {
            console.log(error);
        }
    }

    @wire(getRecord, { recordId: '$recordId', optionalFields: [CONTACT_PHONE_APPROVAL, FINANCE_PHONE_APPROVAL] })
    wiredRecord() {
        if (this._wiredCheckPWA) refreshApex(this._wiredCheckPWA);
    }

    // ── Regular Har Habitoh ──────────────────────────────────────────────────
    getInformationFromHarHabitoh(event) {
        event.preventDefault();
        if (this._isSending || this.hasPendingRequest) return;
        this._isSending = true;

        if (!this.isSubscribed) {
            this.registerErrorListener();
            this.subscribeToSuccessEvent();
            this.subscribeToErrorEvent();
        }

        sendDataToHarHabitoh({ recordId: this.recordId })
            .then(() => {
                this.hasPendingRequest = true;
                this.dispatchEvent(new ShowToastEvent({
                    title: HARHABITUCHEVENTSUCCESSMESSAGE,
                    message: EXTERNALREQUESTEVENTMESSAGE,
                    variant: 'success'
                }));
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            })
            .catch((error) => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Permission Error',
                    message: error.body.message,
                    variant: 'error'
                }));
            })
            .finally(() => { this._isSending = false; });
    }

    // ── Child Insurance Modal ────────────────────────────────────────────────
    handleOpenChildModal(event) {
        event.preventDefault();
        this._childRowCounter = 0;
        this.childRows = [this._newRow()];
        this.showChildModal = true;
    }

    handleCloseChildModal() {
        this.showChildModal = false;
        this.childRows = [];
    }

    handleAddChild() {
        this.childRows = [...this.childRows, this._newRow()];
    }

    handleRemoveChild(event) {
        const rowId = Number(event.currentTarget.dataset.rowid);
        this.childRows = this.childRows.filter((r) => r.id !== rowId);
    }

    handleChildNameChange(event) {
        const rowId = Number(event.currentTarget.dataset.rowid);
        const val = event.target.value;
        this.childRows = this.childRows.map((r) =>
            r.id === rowId
                ? { id: r.id, fullName: val, idNumber: r.idNumber, birthDate: r.birthDate }
                : { id: r.id, fullName: r.fullName, idNumber: r.idNumber, birthDate: r.birthDate }
        );
    }

    handleChildIdChange(event) {
        const rowId = Number(event.currentTarget.dataset.rowid);
        const val = event.target.value;
        this.childRows = this.childRows.map((r) =>
            r.id === rowId
                ? { id: r.id, fullName: r.fullName, idNumber: val, birthDate: r.birthDate }
                : { id: r.id, fullName: r.fullName, idNumber: r.idNumber, birthDate: r.birthDate }
        );
    }

    handleChildDateChange(event) {
        const rowId = Number(event.currentTarget.dataset.rowid);
        const val = event.target.value;
        this.childRows = this.childRows.map((r) =>
            r.id === rowId
                ? { id: r.id, fullName: r.fullName, idNumber: r.idNumber, birthDate: val }
                : { id: r.id, fullName: r.fullName, idNumber: r.idNumber, birthDate: r.birthDate }
        );
    }

    handleSubmitChildRequest(event) {
        event.preventDefault();
        // Unwrap LWC Proxy to get plain values
        const children = JSON.parse(JSON.stringify(this.childRows)).map((r) => ({
            fullName: r.fullName,
            idNumber: r.idNumber,
            birthDate: r.birthDate
        }));

        const valid = children.every((c) => c.fullName && c.idNumber && c.birthDate);
        if (!valid) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'שגיאה',
                message: 'נא למלא שם, ת.ז ותאריך לידה לכל ילד',
                variant: 'error'
            }));
            return;
        }

        this._isSendingChild = true;
        sendChildInsuranceRequest({
            parentContactId: this.recordId,
            childrenJson: JSON.stringify(children)
        })
            .then(() => {
                this.hasPendingChildRequest = true;
                this.showChildModal = false;
                this.dispatchEvent(new ShowToastEvent({
                    title: 'הר ביטוח לילד',
                    message: 'הבקשה נשלחה בהצלחה',
                    variant: 'success'
                }));
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            })
            .catch((error) => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'שגיאה בשליחת בקשת הר ביטוח לילד',
                    message: error.body?.message ?? error.message,
                    variant: 'error'
                }));
            })
            .finally(() => { this._isSendingChild = false; });
    }

    _newRow() {
        return { id: ++this._childRowCounter, fullName: '', idNumber: '', birthDate: '' };
    }

    // ── Event Bus ────────────────────────────────────────────────────────────
    subscribeToErrorEvent() {
        subscribe(this.errorChannelName, -1, this.errorMessageCallback.bind(this))
            .then((response) => { this.errorSubscription = response; this.isSubscribed = true; });
    }

    subscribeToSuccessEvent() {
        subscribe(this.successChannelName, -1, this.successMessageCallback.bind(this))
            .then((response) => { this.successSubscription = response; this.isSubscribed = true; });
    }

    errorMessageCallback(response) {
        const status = JSON.parse(response.data.payload.Error_Status__c);
        this.dispatchEvent(new ShowToastEvent({
            title: 'Har Habitoh Data Request Error',
            message: status.message,
            variant: 'error'
        }));
        notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
    }

    successMessageCallback(response) {
        const status = JSON.parse(response.data.payload.Success_Status__c);
        this.dispatchEvent(new ShowToastEvent({
            title: 'Har Habitoh Data Request Success',
            message: status.message,
            variant: 'success'
        }));
        notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
    }

    registerErrorListener() {
        onError((error) => { console.log('Received error from server: ', JSON.stringify(error)); });
    }
}