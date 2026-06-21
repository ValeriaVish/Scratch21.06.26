import { LightningElement, api } from 'lwc';

export default class PowerOfAttorneyFlow extends LightningElement {
    @api recordId;
    @api flowApiName;
    @api agencyId;

    get inputVariables() {
        const vars = [
            { name: 'recordId', type: 'String', value: this.recordId }
        ];
        if (this.agencyId) {
            vars.push({
                name: 'agencyId',
                type: 'String',
                value: this.agencyId
            });
        }
        return vars;
    }

    handleStatusChange(event) {
        const status = event.detail.status;
        if (status === 'FINISHED') {
            this.dispatchEvent(new CustomEvent('flowfinished'));
        }
    }
}