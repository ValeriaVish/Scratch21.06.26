import { LightningElement, api, track } from 'lwc';
import buttonLabel from '@salesforce/label/c.Elementary_Calculator';

export default class ElementaryCalculationPanel extends LightningElement {
    @api recordId; // This will be auto-passed by Salesforce on object pages
    @track buttonLabel = buttonLabel; // This will be auto-passed by Salesforce on object pages

    @track isModalOpen = false;

    openCalculationModal = () => {
        this.isModalOpen = true;
    };
    closeModal = () => {
        this.isModalOpen = false;
    };
}