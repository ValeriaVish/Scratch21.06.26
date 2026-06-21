// Standart Methods
import { LightningElement, wire, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import getStatus from '@salesforce/apex/ContactSummeryReportController.getStatus';

import INFORMATION_STATUS_LABEL from '@salesforce/label/c.Information_Status';
import HAR_HABITOH_LABEL from '@salesforce/label/c.Har_Habitoh';
import MISLAKA_LABEL from '@salesforce/label/c.Mislaka';
import PRODUKZIA_LABEL from '@salesforce/label/c.Produkzia';
import POWER_OF_ATTORNEY_LABEL from '@salesforce/label/c.Power_of_Attorney';
import POLICIES_RECIEVED_LABEL from '@salesforce/label/c.Policies_Received_from_Insurance_Companies';

export default class summeryClientPanelReleted extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    @track directionClass = 'ltr'; // Default is LTR
    @track client = true;
    @track labels = {
        informationStatusLabel: INFORMATION_STATUS_LABEL,
        harHabitohLabel: HAR_HABITOH_LABEL,
        mislakaLabel: MISLAKA_LABEL,
        produkziaLabel: PRODUKZIA_LABEL,
        powerOfAttorneyLabel: POWER_OF_ATTORNEY_LABEL,
        policiesRecivedLabel: POLICIES_RECIEVED_LABEL
    };
    @track status_json;
    @track error;

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant // 'error', 'success', 'warning', 'info' are available
        });
        this.dispatchEvent(event);
    }

    connectedCallback() {
        this.setDirectionBasedOnLang();
    }

    setDirectionBasedOnLang() {
        const userLang = document.documentElement.getAttribute('lang');
        // Assuming languages like 'ar', 'he' (Arabic, Hebrew) should be rtl
        this.directionClass = ['ar', 'he'].includes(userLang.substring(0, 2))
            ? 'rtl'
            : 'ltr';
    }

    @wire(getStatus, { contactId: '$recordId' })
    loadStatus({ error, data }) {
        if (data) {
            this.status_json = data;
            console.log('this.status_json: ', this.status_json);
        } else if (error) {
            console.error('Error loading client data:', error);
        }
    }
}