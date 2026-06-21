import { LightningElement, api } from 'lwc';

export default class PratCalculatorPolicyResultsView extends LightningElement {
    @api summaryRows = [];
    @api coverageRows = [];
    @api isHebrew = false;
    @api showExistingPolicy = false;
    @api isOperationCreated = false;

    get modalTitle() {
        return this.isHebrew ? 'תוצאות חישוב' : 'Calculation Results';
    }

    get existingPolicyHeader() {
        return this.isHebrew ? 'פוליסה קיימת' : 'Existing Policy';
    }

    get newPolicyHeader() {
        return this.isHebrew ? 'פוליסה חדשה' : 'New Policy';
    }

    get fieldColumnHeader() {
        return this.isHebrew ? 'שדה' : 'Field';
    }

    get valueColumnHeader() {
        return this.isHebrew ? 'ערך' : 'Value';
    }

    get saveLabel() {
        return this.isHebrew ? 'שמור פעולה' : 'Save Operation';
    }

    get cancelLabel() {
        return this.isHebrew ? 'ביטול' : 'Cancel';
    }

    handleSave() {
        this.dispatchEvent(new CustomEvent('save'));
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }
}