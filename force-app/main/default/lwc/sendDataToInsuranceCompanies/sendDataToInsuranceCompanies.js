import { LightningElement, api } from 'lwc';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';

import sendDataToInsuranceCompanies from '@salesforce/apex/InsuranceCompaniesController.sendDataToInsuranceCompanies';

export default class SendData extends LightningElement {
    @api recordId;

    isSubscribed = false;

    isExecuting = false;

    @api invoke() {
        if (this.isExecuting) {
            return;
        }

        this.isExecuting = true;

        sendDataToInsuranceCompanies({ recordId: this.recordId })
            .then(() => {
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            })
            .finally(() => {
                this.isExecuting = false;
            });
    }
}