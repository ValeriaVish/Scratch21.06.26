import { LightningElement, api } from 'lwc';

export default class PratCalculatorFieldChangeIndicator extends LightningElement {
    /** Whether the field value differs from its original. Controls visibility. */
    @api isChanged = false;

    /** Pre-formatted original value string, ready for display below the field. */
    @api originalValue = '';

    /** Opaque key passed back in the revert event so the parent knows which field. */
    @api fieldKey = '';

    /** Pass true when the UI is in a RTL language (e.g. Hebrew) so the row aligns to inline-end correctly. */
    @api isRtl = false;

    get revertRowClass() {
        return this.isRtl ? 'revert-row rtl' : 'revert-row';
    }

    handleRevert(event) {
        event.stopPropagation();
        this.dispatchEvent(
            new CustomEvent('revert', {
                detail: { fieldKey: this.fieldKey },
                bubbles: false
            })
        );
    }
}