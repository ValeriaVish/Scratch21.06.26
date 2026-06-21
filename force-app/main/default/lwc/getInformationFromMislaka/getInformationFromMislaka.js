import { LightningElement, api, wire, track } from 'lwc';
import { notifyRecordUpdateAvailable, getRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { subscribe, onError } from 'lightning/empApi';
import USER_ID from '@salesforce/user/Id';

import sendDataToMislaka from '@salesforce/apex/MislakaController.sendDataToMislaka';
import checkPowerOfAttorney from '@salesforce/apex/MislakaController.checkPowerOfAttorney';
import hasPendingMislakaRequest from '@salesforce/apex/MislakaController.hasPendingMislakaRequest';
import isPortalUser from '@salesforce/apex/UserHelper.isPortalUser';

import CONTACT_PHONE_APPROVAL from '@salesforce/schema/Contact.Client_Approved_POA_by_Phone__c';
import FINANCE_PHONE_APPROVAL from '@salesforce/schema/Finance_Consult__c.Client_Approved_POA_by_Phone__c';

import POWEROFATTORNEYMESSAGELABEL from '@salesforce/label/c.Not_Have_Power_Of_Attorney';
import MISLAKAEVENTSUCCESSMESSAGE from '@salesforce/label/c.Mislaka_Event_Success_Message';
import EXTERNALREQUESTEVENTMESSAGE from '@salesforce/label/c.Externel_Request_Event_Message';

export default class GetInformationFromMislaka extends LightningElement {
    @api recordId;
    @track isInternalUser = true;
    @track flowInputVariables = [];
    errorSubscription = {};
    successSubscription = {};

    errorChannelName = '/event/ProFin__Mislaka_Custom_Error__e';
    successChannelName = '/event/ProFin__Mislaka_Success_Response__e';

    isSubscribed = false;
    @track havePWA;
    @track hasPendingRequest = false;
    @track powerOfAttorneyMessage = POWEROFATTORNEYMESSAGELABEL;

    connectedCallback() {
        isPortalUser({ userId: USER_ID })
            .then((result) => {
                this.isInternalUser = !result; // false if portal user
                if (!this.isInternalUser) {
                    this.flowInputVariables = [
                        {
                            name: 'recordId',
                            type: 'String',
                            value: this.recordId
                        }
                    ];
                }
            })
            .catch((error) => {
                console.error('User type check failed', error);
            });

        this.checkPending();
    }

    checkPending() {
        hasPendingMislakaRequest({ recordId: this.recordId })
            .then((result) => {
                this.hasPendingRequest = result;
            })
            .catch(() => {
                this.hasPendingRequest = false;
            });
    }

    _wiredCheckPWA;

    @wire(checkPowerOfAttorney, { recordId: '$recordId' })
    checkPWA(result) {
        this._wiredCheckPWA = result;
        const { error, data } = result;
        if (data) {
            if (data.isContact) {
                this.havePWA = data.contactPWA ?? false;
            } else {
                this.havePWA = data.financePWA ?? false;
            }
        } else if (error) {
            console.log(error);
        }
    }

    @wire(getRecord, { recordId: '$recordId', optionalFields: [CONTACT_PHONE_APPROVAL, FINANCE_PHONE_APPROVAL] })
    wiredRecord() {
        if (this._wiredCheckPWA) {
            refreshApex(this._wiredCheckPWA);
        }
    }

    _isSending = false;

    get isSending() {
        return this._isSending;
    }
    get isButtonDisabled() {
        return this._isSending || this.hasPendingRequest;
    }
    get sendButtonLabel() {
        if (this.hasPendingRequest) return 'בקשה ממתינה לעיבוד...';
        if (this._isSending) return 'שולח...';
        return 'קבלת מידע ממסלקה';
    }

    getInformationFromMislaka(event) {
        event.preventDefault();
        if (this._isSending) return;
        this._isSending = true;

        if (!this.isSubscribed) {
            this.registerErrorListener();
            this.subscribeToSuccessEvent();
            this.subscribeToErrorEvent();
        }

        sendDataToMislaka({ recordId: this.recordId })
            .then(() => {
                this.hasPendingRequest = true;
                const evt = new ShowToastEvent({
                    title: MISLAKAEVENTSUCCESSMESSAGE,
                    message: EXTERNALREQUESTEVENTMESSAGE,
                    variant: 'success'
                });
                this.dispatchEvent(evt);
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            })
            .catch((error) => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Permission Error',
                        message: error.body.message,
                        variant: 'error'
                    })
                );
            })
            .finally(() => {
                this._isSending = false;
            });
    }

    subscribeToErrorEvent() {
        subscribe(
            this.errorChannelName,
            -1,
            this.errorMessageCallback.bind(this)
        ).then((response) => {
            this.errorSubscription = response;
            this.isSubscribed = true;
        });
    }

    subscribeToSuccessEvent() {
        subscribe(
            this.successChannelName,
            -1,
            this.successMessageCallback.bind(this)
        ).then((response) => {
            console.log('subscribed - mislaka');
            this.successSubscription = response;
            this.isSubscribed = true;
        });
    }

    errorMessageCallback(response) {
        const status = JSON.parse(response.data.payload.Error_Status__c);
        const evt = new ShowToastEvent({
            title: 'Mislaka Data Request Error',
            message: status.message,
            variant: 'error'
        });
        this.dispatchEvent(evt);
        notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
    }

    successMessageCallback(response) {
        console.log('mislaka success response : ' + JSON.stringify(response));
        const status = JSON.parse(response.data.payload.Success_Status__c);
        const evt = new ShowToastEvent({
            title: 'Mislaka Data Request Success',
            message: status.message,
            variant: 'success'
        });
        this.dispatchEvent(evt);
        notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
    }

    registerErrorListener() {
        // Invoke onError empApi method
        onError((error) => {
            console.log('Received error from server: ', JSON.stringify(error));
        });
    }
}