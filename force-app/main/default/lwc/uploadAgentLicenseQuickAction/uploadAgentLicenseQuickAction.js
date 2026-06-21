import { LightningElement, api, wire } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import HAS_LICENSE_FIELD from '@salesforce/schema/Account.Has_Agent_License_File__c';
import LICENSE_FILE_ID_FIELD from '@salesforce/schema/Account.Agent_License_File_Id__c';
import NAME_FIELD from '@salesforce/schema/Account.Name';
import linkLicenseFileToAgency from '@salesforce/apex/InsuranceCompaniesController.linkLicenseFileToAgency';

export default class UploadAgentLicenseQuickAction extends LightningElement {
    @api recordId; // Account Id, injected by the quick action framework

    isHebrew = true;
    confirmedReplace = false;
    uploadErrorMessage = null;

    @wire(getRecord, {
        recordId: '$recordId',
        fields: [HAS_LICENSE_FIELD, LICENSE_FILE_ID_FIELD, NAME_FIELD]
    })
    account;

    connectedCallback() {
        const userLang = document.documentElement.getAttribute('lang') || '';
        this.isHebrew = ['ar', 'he'].includes(userLang.substring(0, 2));
    }

    get hasExistingLicense() {
        return Boolean(getFieldValue(this.account.data, HAS_LICENSE_FIELD));
    }

    get existingLicenseUrl() {
        const fileId = getFieldValue(this.account.data, LICENSE_FILE_ID_FIELD);
        return fileId ? `/lightning/r/ContentDocument/${fileId}/view` : null;
    }

    get agencyName() {
        return getFieldValue(this.account.data, NAME_FIELD) || '';
    }

    get labelErrorBlockTitle() {
        return this.isHebrew
            ? 'לא ניתן להעלות את הרישיון'
            : 'License upload blocked';
    }

    get labelErrorAgencyLabel() {
        return this.isHebrew ? 'סוכנות' : 'Agency';
    }

    get labelErrorAdminHint() {
        return this.isHebrew
            ? 'פנה למנהל המערכת לעדכון פרטי הסוכנות.'
            : 'Contact your admin to update the agency record.';
    }

    get labelViewCurrent() {
        return this.isHebrew ? 'צפה ברישיון הנוכחי' : 'View current license';
    }

    get showConfirmStep() {
        // Show the replace-confirmation step only when an existing license is on file
        // and the user hasn't confirmed yet. Wait for the wire to load first.
        return (
            this.account &&
            this.account.data &&
            this.hasExistingLicense &&
            !this.confirmedReplace
        );
    }

    get showUploadStep() {
        return !this.showConfirmStep;
    }

    get labelUpload() {
        return this.isHebrew ? 'העלאת רישיון סוכן' : 'Upload License File';
    }

    get labelUploadHint() {
        return this.isHebrew
            ? 'בחר קובץ PDF, PNG או JPG של רישיון הסוכנות. הקובץ יישמר בכרטיס הסוכנות.'
            : 'Select a PDF, PNG or JPG of the agency license. The file will be saved on the agency record.';
    }

    get labelSuccessTitle() {
        return this.isHebrew ? 'הצלחה' : 'Success';
    }

    get labelSuccessMessage() {
        return this.isHebrew
            ? 'הרישיון הועלה בהצלחה.'
            : 'License uploaded successfully.';
    }

    get labelErrorTitle() {
        return this.isHebrew ? 'העלאה נכשלה' : 'Upload failed';
    }

    get labelGenericError() {
        return this.isHebrew
            ? 'אירעה שגיאה בלתי צפויה.'
            : 'An unexpected error occurred.';
    }

    get labelReplaceTitle() {
        return this.isHebrew
            ? 'החלפת רישיון קיים'
            : 'Replace existing license?';
    }

    get labelReplaceText() {
        return this.isHebrew
            ? 'כבר קיים רישיון סוכנות שהועלה. העלאת קובץ חדש תחליף את הרישיון הנוכחי. הקובץ הקודם יישאר ברשימת הקבצים של הסוכנות עד שמנהל ימחק אותו ידנית.'
            : "A license file is already on record. Uploading a new file will replace the current one as the active license. The previous file will remain in the agency's Files list until an admin deletes it manually.";
    }

    get labelContinue() {
        return this.isHebrew ? 'המשך' : 'Continue';
    }

    get labelCancel() {
        return this.isHebrew ? 'ביטול' : 'Cancel';
    }

    handleConfirmReplace() {
        this.confirmedReplace = true;
    }

    handleCancelReplace() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    async handleLicenseUploaded(event) {
        const file =
            event.detail && event.detail.files && event.detail.files[0];
        if (!file) {
            return;
        }
        // Clear any prior inline error before retrying
        this.uploadErrorMessage = null;
        try {
            await linkLicenseFileToAgency({
                accountId: this.recordId,
                contentDocumentId: file.documentId
            });
            this.dispatchEvent(
                new ShowToastEvent({
                    title: this.labelSuccessTitle,
                    message: this.labelSuccessMessage,
                    variant: 'success'
                })
            );
            this.dispatchEvent(new CloseActionScreenEvent());
        } catch (e) {
            // No toast — the inline error block is persistent and lives in the QA body
            this.uploadErrorMessage =
                (e && e.body && e.body.message) || this.labelGenericError;
            // Don't close — let the user see the inline error and retry or dismiss manually
        }
    }

    dismissUploadError() {
        this.uploadErrorMessage = null;
    }
}