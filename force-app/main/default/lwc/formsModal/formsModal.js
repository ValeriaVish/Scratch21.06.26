import { LightningElement, track, api } from 'lwc';

export default class Modal extends LightningElement {
    @track isOpen = false;
    @api formUrl = ''; // Now public, parent can set it
    @track loading = true;

    @api
    open() {
        this.isOpen = true;
        this.loading = true;
    }

    close() {
        this.isOpen = false;
        this.dispatchEvent(new CustomEvent('close'));
    }

    handleIframeLoad() {
        this.loading = false;
    }
}