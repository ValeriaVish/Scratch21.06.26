import { LightningElement, api } from 'lwc';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { subscribe, unsubscribe, onError } from 'lightning/empApi';

import sendDataToMislaka from '@salesforce/apex/MislakaController.sendDataToMislaka';

export default class SendData extends LightningElement {
    @api recordId;

    errorSubscription = {};
    successSubscription = {};

    errorChannelName = '/event/ProFin__Mislaka_Custom_Error__e';
    successChannelName = '/event/ProFin__Mislaka_Success_Response__e';

    isSubscribed = false;

    isExecuting = false;

    @api invoke() {
        if (this.isExecuting) {
            return;
        }

        if (!this.isSubscribed) {
            this.registerErrorListener();
            this.subscribeToSuccessEvent();
            this.subscribeToErrorEvent();
        }

        this.isExecuting = true;

        const evt = new ShowToastEvent({
            title: 'Mislaka Data Request Info',
            message: 'Request Pending',
            variant: 'info'
        });
        this.dispatchEvent(evt);

        sendDataToMislaka({ recordId: this.recordId })
            .then(() => {
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            })
            .finally(() => {
                this.isExecuting = false;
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

    toggleSubscribtion() {
        // eslint-disable-next-line no-unused-vars
        unsubscribe(this.errorSubscription, (response) => {
            this.isSubscribed = false;
        });
        // eslint-disable-next-line no-unused-vars
        unsubscribe(this.successSubscription, (response) => {
            this.isSubscribed = false;
        });
    }

    registerErrorListener() {
        // Invoke onError empApi method
        onError((error) => {
            console.log('Received error from server: ', JSON.stringify(error));
        });
    }
}