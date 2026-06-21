//@ts-check
import { api, track } from 'lwc';
import LightningModal from 'lightning/modal';

import { labels } from './labels';
import { formsService } from 'c/formsService';

const fieldNames = {
    file: 'file',
    description: 'description'
};

export default class FileUploadingModal extends LightningModal {
    @api category;
    @api recordId;

    @track errors = [];
    @track editData = {
        file: null,
        description: ''
    };

    get labels() {
        return labels;
    }
    get fieldNames() {
        return fieldNames;
    }

    /**@returns {*} */
    getFormFields() {
        return [...this.template.querySelectorAll('[data-form-field]')];
    }

    /**
     *
     * @param {*} event
     */
    fieldChangedHandler(event) {
        const target = event.target;
        const fieldData = formsService.fieldChangedHandler(target);
        this.editData = Object.assign({}, this.editData, fieldData);
    }

    validate() {
        let isValid = true;
        const fields = this.getFormFields();
        fields.forEach((field) => {
            field.reportValidity();
            isValid = isValid && field.checkValidity();
        });

        if (!this.editData.file) {
            isValid = false;
        }

        return isValid;
    }

    resetErrors() {
        this.errors = [];
    }
}