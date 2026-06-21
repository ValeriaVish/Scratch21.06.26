import { LightningElement, api, track } from 'lwc';
import { iconService } from 'c/iconService';
import { ClassSet } from 'c/utils';
import { labels } from './labels';

/**
 * @typedef {Object} UploadedFile
 * @property {string} documentId
 * @property {string} name
 */

export default class FileUploadInput extends LightningElement {
    @api label = '';
    @api accept;
    @api name;
    @api required = false;
    @api recordId = '';
    @api disabled = false;

    @track isLoading = false;
    @track error = '';
    /**
     * @type {UploadedFile}
     */
    @track _value = null;

    @api
    get value() {
        return this._value;
    }
    set value(val) {
        this._value = val;
    }

    icons = {
        arrowUp: iconService.getIconPath('utility:arrowUp')
    };

    connectedCallback() {}

    disconnectedCallback() {}

    get labels() {
        return labels;
    }

    get fileName() {
        return this._value && this._value.name;
    }

    get formElementClassName() {
        return new ClassSet('slds-form-element file-input file-input_upload')
            .add({
                'slds-has-error': !!this.error
            })
            .toString();
    }

    /**@returns {*} */
    getUploaderLabel() {
        return this.template.querySelector('[data-uploader-label]');
    }

    uploadClickHandler() {
        if (this.disabled) {
            return;
        }
        const uploaderLabel = this.getUploaderLabel();
        uploaderLabel.click();
    }

    /**
     *
     * @param {*} event
     */
    fileUploadedHandler(event) {
        const { detail } = event;
        const file = detail.files[0];
        this._value = file;
        console.log('this._value', JSON.stringify(this._value));

        this.showHelpMessageIfInvalid();
        this.emitFileChange();
    }

    @api
    showHelpMessageIfInvalid() {
        this.reportValidity();
    }

    @api
    checkValidity() {
        if (!this.required) {
            return true;
        }
        return !!this._value;
    }

    @api
    reportValidity() {
        const isValid = this.checkValidity();

        if (!isValid) {
            this.error = labels.ThisFieldIsRequired;
        } else {
            this.resetErrors();
        }
        return isValid;
    }

    @api
    setCustomValidity(message) {
        this.error = message;
    }

    @api resetErrors() {
        this.error = '';
    }

    @api setError(error) {
        this.error = error;
    }

    emitFileChange() {
        this.dispatchEvent(
            new CustomEvent('changefile', {
                detail: {
                    value: this._value
                }
            })
        );
    }
}