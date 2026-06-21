import { api, track } from 'lwc';
import LightningModal from 'lightning/modal';
import { labels } from './labels';
import { errorsService } from 'c/errorsService';
import { formsService } from 'c/formsService';
import { igaUploadedFilesService } from 'c/igaUploadedFilesService';

const fieldNames = {
    title: 'title',
    description: 'description'
};
export default class EditUploadedFileDetailsModal extends LightningModal {
    @api modalParams;
    isLoading = false;
    @track errors = [];
    @track editData = {
        id: '',
        title: '',
        description: ''
    };
    category = '';
    recordId = '';
    file = null;

    connectedCallback() {
        this.recordId = this.modalParams.recordId;
        this.category = this.modalParams.category;
        this.editData = Object.assign({}, this.editData, this.modalParams.file);
    }

    get labels() {
        return labels;
    }
    get fieldNames() {
        return fieldNames;
    }

    /**@returns {*[]} */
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

    cancelClickHandler() {
        this.emitClose();
    }

    submitClickHandler() {
        this.resetErrors();

        const isValid = this.validate();
        if (!isValid) {
            return;
        }

        this.isLoading = true;

        const { id, title, description } = this.editData;

        // Single round-trip — rename + describe via the server-side
        // Elevator (without sharing), so any user can rename a file
        // they can see regardless of who originally uploaded it.
        igaUploadedFilesService
            .changeFileTitleAndDescription(id, title, description)
            .then((file) => {
                this.isLoading = false;
                this.emitClose(file);
            })
            .catch((err) => {
                this.isLoading = false;
                this.errors = errorsService.buildServerErrorsArray(err);
            });
    }

    validate() {
        let isValid = true;
        const fields = this.getFormFields();
        fields.forEach((field) => {
            field.reportValidity();
            isValid = isValid && field.checkValidity();
        });

        return isValid;
    }

    closeErrorsHandler() {
        this.resetErrors();
    }

    resetErrors() {
        this.errors = [];
    }

    /**
     *
     * @param {*} [result]
     */
    emitClose(result) {
        this.close(result);
    }
}