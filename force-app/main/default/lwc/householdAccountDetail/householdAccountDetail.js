import { LightningElement, api } from 'lwc';

export default class HouseholdAccountDetail extends LightningElement {
    @api account;
    @api label;

    handleMergeBtn(event) {
        event.preventDefault();
        this.dispatchEvent(
            new CustomEvent('merge', {
                detail: this.account.Id
            })
        );
    }
}