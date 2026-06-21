import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import {
    getRecord,
    getFieldValue,
    notifyRecordUpdateAvailable
} from 'lightning/uiRecordApi';
import callGetCarInsurance from '@salesforce/apex/GetCarInsuranceController.callGetCarInsurance';
import RECORDTYPE_DEVNAME_FIELD from '@salesforce/schema/Offer__c.RecordType.DeveloperName';

const FIELDS = [RECORDTYPE_DEVNAME_FIELD];

export default class GetCarInsurance extends LightningElement {
    @api recordId;
    isLoading = false;
    lastStatusMessage = '';
    lastStatusVariant = '';
    recordTypeDevName;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredOffer({ data }) {
        if (data) {
            this.recordTypeDevName = getFieldValue(
                data,
                RECORDTYPE_DEVNAME_FIELD
            );
        }
    }

    get isCarOffer() {
        return this.recordTypeDevName === 'Car';
    }

    async handleClick() {
        this.isLoading = true;
        this.lastStatusMessage = '';
        try {
            const result = await callGetCarInsurance({ offerId: this.recordId });
            if (result && result.success) {
                this.lastStatusMessage = `הצעה התקבלה (HTTP ${result.statusCode}). התוצאה נשמרה בשדה Car Insurance Result.`;
                this.lastStatusVariant = 'success';
                this.toast(
                    'הצליח',
                    'הצעת ביטוח התקבלה ונשמרה',
                    'success'
                );
            } else {
                const detail =
                    result && result.responseBody
                        ? `HTTP ${result.statusCode}`
                        : (result && result.errorMessage) || 'שגיאה לא ידועה';
                this.lastStatusMessage = `הקריאה נכשלה: ${detail}. הפרטים נשמרו בשדה Car Insurance Result.`;
                this.lastStatusVariant = 'error';
                this.toast('הקריאה נכשלה', detail, 'error');
            }
            await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
        } catch (e) {
            const msg =
                (e && e.body && e.body.message) ||
                (e && e.message) ||
                'שגיאה לא ידועה';
            this.lastStatusMessage = msg;
            this.lastStatusVariant = 'error';
            this.toast('שגיאה', msg, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    toast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}