import { LightningElement, api, wire } from 'lwc';
import getAgencyDetails from '@salesforce/apex/InsuranceCompaniesController.getAgencyDetails';

export default class PowerOfAttorney extends LightningElement {
    @api recordId;
    @api flowApiName; // kept for backward compatibility, no longer used

    displayPanel = false;
    isLoading = true;
    errorCode = null;
    _agencyId = undefined;

    get isHebrew() {
        const lang = document.documentElement.getAttribute('lang') || '';
        return ['ar', 'he'].includes(lang.substring(0, 2));
    }

    get hasError() {
        return this.errorCode != null;
    }

    get errorMessage() {
        if (this.errorCode === 'NO_VAT') {
            return this.isHebrew
                ? 'המשתמש אינו מוגדר עם מספר רישיון סוכנות - פנה למנהל המערכת'
                : 'User is not configured with an agency license number - contact your admin';
        }
        if (this.errorCode === 'NO_AGENCY') {
            return this.isHebrew
                ? 'לא נמצא חשבון מרכז רווח עם מספר רישיון סוכנות תואם - פנה למנהל המערכת'
                : 'No profit center account found with a matching agency license number - contact your admin';
        }
        return this.isHebrew
            ? 'שגיאה בטעינת הרכיב - פנה למנהל המערכת'
            : 'Error loading component - contact your admin';
    }

    @wire(getAgencyDetails)
    wiredAgencyDetails({ data, error }) {
        if (data !== undefined) {
            if (data.errorCode) {
                this.errorCode = data.errorCode;
                this.isLoading = false;
            } else {
                this._agencyId = data.account ? data.account.Id : null;
                if (this._agencyId) {
                    this.isLoading = false;
                    this.displayPanel = true;
                } else {
                    this.errorCode = 'NO_AGENCY';
                    this.isLoading = false;
                }
            }
        } else if (error) {
            this.errorCode = 'ERROR';
            this.isLoading = false;
        }
    }
}