import LightningModal from 'lightning/modal';
import { track, api } from 'lwc';
import { labels } from './labels';

export default class ConfirmModal extends LightningModal {
    @api modalParams;
    @track modalData = {
        title: labels.Confirmation,
        text: 'Confirm?',
        acceptLabel: labels.Yes,
        declineLabel: labels.No
    };
    get labels() {
        return labels;
    }

    connectedCallback() {
        this.modalData = Object.assign(this.modalData, this.modalParams);
    }

    disconnectedCallback() {}

    declineClickHandler() {
        this.emitClose(false);
    }
    acceptClickHandler() {
        this.emitClose(true);
    }
    emitClose(result) {
        this.close(result);
    }
}