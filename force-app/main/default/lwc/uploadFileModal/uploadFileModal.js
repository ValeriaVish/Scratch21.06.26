import { api, track } from 'lwc';
import LightningModal from 'lightning/modal';

import { labels } from './labels';
import { errorsService } from 'c/errorsService';
import { formsService } from 'c/formsService';
import { igaUploadedFilesService } from 'c/igaUploadedFilesService';

const fieldNames = {
    file: 'file',
    description: 'description'
};

export default class UploadFileModal extends LightningModal {
    @api category;
    @api recordId;

    fileUploadConfig = {
        accept: undefined
    };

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

    submitClickHandler() {
        this.resetErrors();

        const isValid = this.validate();
        if (!isValid) {
            return;
        }

        this.isLoading = true;

        const { file, description } = this.editData;

        igaUploadedFilesService
            .addFile(this.recordId, this.category, file.documentId, description)
            .then((resultFile) => {
                this.isLoading = false;
                this.emitClose(resultFile);
            })
            .catch((err) => {
                this.isLoading = false;
                this.errors = errorsService.buildServerErrorsArray(err);
            });
    }

    cancelClickHandler() {
        this.emitClose();
    }

    changeFileHandler(event) {
        const { detail } = event;
        const { value } = detail;
        this.editData.file = value;
    }

    resetErrors() {
        this.errors = [];
    }

    emitClose(result) {
        this.close(result);
    }
}