import { LightningElement, track } from 'lwc';
import getSettings from '@salesforce/apex/MessagingSettingsController.getSettings';
import saveSettings from '@salesforce/apex/MessagingSettingsController.saveSettings';
import addCreditsApex from '@salesforce/apex/MessagingSettingsController.addCredits';
import unblockApex from '@salesforce/apex/MessagingSettingsController.unblock';

export default class MessagingSettings extends LightningElement {
    @track settings = null;
    @track form = {};
    @track isLoading = true;
    @track isSaving = false;
    @track errorMsg = null;
    @track successMsg = null;
    @track creditsToAdd = 100;

    connectedCallback() {
        this.loadSettings();
    }

    loadSettings() {
        this.isLoading = true;
        this.errorMsg = null;
        getSettings()
            .then((result) => {
                this.settings = result || {};
                this.form = {
                    twilioAccountSid: result?.twilioAccountSid || '',
                    twilioAuthToken: '',
                    smsSenderNumber: result?.smsSenderNumber || '',
                    whatsappSenderNumber: result?.whatsappSenderNumber || '',
                    adminContactEmail: result?.adminContactEmail || ''
                };
            })
            .catch((err) => {
                this.errorMsg = err?.body?.message || 'שגיאה בטעינת ההגדרות';
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    get creditPercent() {
        if (!this.settings || !this.settings.creditsTotal) return 0;
        return Math.round(
            (this.settings.creditsRemaining / this.settings.creditsTotal) * 100
        );
    }

    get creditBarStyle() {
        const pct = this.creditPercent;
        const color = pct > 30 ? '#2ecc71' : pct > 10 ? '#f39c12' : '#e74c3c';
        return `width:${pct}%; background-color:${color};`;
    }

    handleFieldChange(event) {
        const field = event.target.dataset.field;
        this.form = { ...this.form, [field]: event.target.value };
    }

    handleCreditsToAddChange(event) {
        this.creditsToAdd = parseInt(event.target.value, 10) || 0;
    }

    handleSave() {
        this.isSaving = true;
        this.errorMsg = null;
        this.successMsg = null;
        saveSettings({
            twilioAccountSid: this.form.twilioAccountSid,
            twilioAuthToken: this.form.twilioAuthToken,
            smsSenderNumber: this.form.smsSenderNumber,
            whatsappSenderNumber: this.form.whatsappSenderNumber,
            adminContactEmail: this.form.adminContactEmail
        })
            .then(() => {
                this.successMsg = 'ההגדרות נשמרו בהצלחה';
                this.form = { ...this.form, twilioAuthToken: '' };
                this.loadSettings();
            })
            .catch((err) => {
                this.errorMsg = err?.body?.message || 'שגיאה בשמירת ההגדרות';
            })
            .finally(() => {
                this.isSaving = false;
            });
    }

    handleAddCredits() {
        if (!this.creditsToAdd || this.creditsToAdd <= 0) {
            this.errorMsg = 'יש להזין כמות קרדיטים חיובית';
            return;
        }
        this.isSaving = true;
        this.errorMsg = null;
        this.successMsg = null;
        addCreditsApex({ credits: this.creditsToAdd })
            .then(() => {
                this.successMsg = `${this.creditsToAdd} קרדיטים נוספו בהצלחה`;
                this.creditsToAdd = 100;
                this.loadSettings();
            })
            .catch((err) => {
                this.errorMsg = err?.body?.message || 'שגיאה בהוספת קרדיטים';
            })
            .finally(() => {
                this.isSaving = false;
            });
    }

    handleUnblock() {
        this.isSaving = true;
        this.errorMsg = null;
        unblockApex()
            .then(() => {
                this.successMsg = 'החסימה בוטלה';
                this.loadSettings();
            })
            .catch((err) => {
                this.errorMsg = err?.body?.message || 'שגיאה בביטול החסימה';
            })
            .finally(() => {
                this.isSaving = false;
            });
    }
}