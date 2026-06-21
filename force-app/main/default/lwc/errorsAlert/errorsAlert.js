import { LightningElement, api } from 'lwc';
import { idGeneratorService } from 'c/idGeneratorService';
import { utils } from 'c/utils';

export default class ErrorsAlert extends LightningElement {
    @api error = '';
    /**
     * @type {string[]}
     */
    @api errors = [];
    @api closeable = false;

    get hasErrors() {
        if (this.error) {
            return true;
        }
        return Array.isArray(this.errors) && this.errors.length > 0;
    }

    get errorsList() {
        if (!Array.isArray(this.errors)) {
            return [];
        }
        return this.errors.map((errMessage) => {
            return {
                key: idGeneratorService.guid(),
                message: errMessage
            };
        });
    }

    /**@returns {HTMLElement} */
    getErrorContainer() {
        return this.template.querySelector('[data-error-container]');
    }

    @api focus() {
        utils.timeout().then(() => {
            const containerEl = this.getErrorContainer();
            if (containerEl && containerEl.focus) {
                containerEl.focus();
            }
        });
    }

    closeClickHandler() {
        this.dispatchEvent(new CustomEvent('close'));
    }
}