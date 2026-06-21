import { LightningElement, api } from 'lwc';
import { ClassSet } from 'c/utils';
import { iconService } from 'c/iconService';

const icons = {
    switch: iconService.getIconPath('utility:switch')
};

export default class ExpandableSection extends LightningElement {
    _isOpen = false;
    @api title;
    @api name;

    @api
    get isOpen() {
        return this._isOpen;
    }
    set isOpen(val) {
        this._isOpen = val;
    }

    get toggleIcon() {
        return icons.switch;
    }

    get sectionClassNames() {
        return new ClassSet('slds-section')
            .add({
                'slds-is-open': this._isOpen
            })
            .toString();
    }

    connectedCallback() {}

    disconnectedCallback() {}

    toogleExpandClickHandler() {
        this._isOpen = !this._isOpen;
        this.emitToggle();
    }

    emitToggle() {
        this.dispatchEvent(
            new CustomEvent('toggle', {
                detail: {
                    name: this.name,
                    isOpen: this._isOpen
                }
            })
        );
    }
}