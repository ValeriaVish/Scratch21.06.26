import { LightningElement, api, wire, track } from 'lwc';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import ConfirmModal from 'c/confirmModal';

import checkPowerOfAttorney from '@salesforce/apex/InsuranceCompaniesController.checkPowerOfAttorney';
import sendDataToInsuranceCompanies from '@salesforce/apex/InsuranceCompaniesController.sendDataToInsuranceCompanies';
import getAgencyDetails from '@salesforce/apex/InsuranceCompaniesController.getAgencyDetails';
import hasActiveInsuranceRequest from '@salesforce/apex/InsuranceCompaniesController.hasActiveInsuranceRequest';
import hasHarHabitohPolicies from '@salesforce/apex/InsuranceCompaniesController.hasHarHabitohPolicies';
import linkLicenseFileToAgency from '@salesforce/apex/InsuranceCompaniesController.linkLicenseFileToAgency';

import INSURANCE_COMPANIES_SUCCESS_MESSAGE from '@salesforce/label/c.Insurance_Companies_Success_Message';
import EXTERNALREQUESTEVENTMESSAGE from '@salesforce/label/c.Externel_Request_Event_Message';
import AGENT_LICENSE_UPLOADED_STATUS from '@salesforce/label/c.Agent_License_Uploaded_Status';
import AGENT_LICENSE_NOT_UPLOADED_STATUS from '@salesforce/label/c.Agent_License_Not_Uploaded_Status';
import POA_SIGNED_STATUS from '@salesforce/label/c.POA_Signed_Status';
import POA_NOT_SIGNED_STATUS from '@salesforce/label/c.POA_Not_Signed_Status';

export default class GetInformationFromInsuranceCompanies extends LightningElement {
    @api recordId;
    @api debugMode = false;

    // State properties
    @track hasLicenseFile = false;
    @track isPoaSigned = false;
    // POA is marked Signed but the signed PDF is missing (phone-approved /
    // EasyDoc fetch never delivered). Drives a precise message and keeps the
    // Send button disabled, since the carrier email requires the signed POA.
    @track isPoaSignedNoFile = false;
    @track showUploadModal = false;
    @track dataLoaded = false;
    @track licenseDocumentId;
    @track accountId;
    @track agencyName;
    @track uploadErrorMessage;
    @track hasActiveRequest = false;
    @track hasNoAgencyAccount = false;
    @track hasNoVat = false;
    @track isHebrew = true;
    @track hasHarHabitohPolicy = false;

    // Wire result references for refreshApex
    _wiredPoaResult;
    _wiredAgencyResult;
    _wiredActiveRequestResult;
    _wiredHarHabitohResult;

    label = {
        AGENT_LICENSE_UPLOADED_STATUS,
        AGENT_LICENSE_NOT_UPLOADED_STATUS,
        POA_SIGNED_STATUS,
        POA_NOT_SIGNED_STATUS
    };

    connectedCallback() {
        const userLang = document.documentElement.getAttribute('lang');
        this.isHebrew = ['ar', 'he'].includes(userLang.substring(0, 2));
    }

    get labelLicenseOnRecord() {
        return this.isHebrew
            ? 'קובץ הרישיון נמצא במערכת.'
            : 'License file is on record.';
    }

    get labelLicenseRequired() {
        return this.isHebrew
            ? 'לחץ להעלאה - נדרש לתקשורת עם חברות הביטוח'
            : 'Click to upload - required to communicate with insurance companies';
    }

    get labelPoaSigned() {
        return this.isHebrew
            ? 'הלקוח חתם על ההסכם הנדרש.'
            : 'Client has signed the necessary agreement.';
    }

    get labelWaitingForSignature() {
        return this.isHebrew
            ? 'ממתין לחתימת הלקוח.'
            : 'Waiting for client signature.';
    }

    // Message shown under the POA step when it is NOT usable. Distinguishes
    // "marked Signed but no document attached" (must e-sign / upload) from the
    // plain "waiting for signature" case, so the agent knows why Send is blocked.
    get poaWaitingMessage() {
        if (this.isPoaSignedNoFile) {
            return this.isHebrew
                ? 'ייפוי הכוח סומן כחתום אך לא נמצא מסמך חתום.'
                : 'POA marked signed but no signed document found.';
        }
        return this.labelWaitingForSignature;
    }

    get labelNoVat() {
        return this.isHebrew
            ? 'המשתמש אינו מוגדר עם מספר רישיון סוכנות - פנה למנהל המערכת'
            : 'User is not configured with an agency license number - contact your admin';
    }

    get labelNoAgencyAccount() {
        return this.isHebrew
            ? 'לא נמצא חשבון מרכז רווח עם מספר רישיון סוכנות תואם - פנה למנהל המערכת'
            : 'No profit center account found with a matching agency license number - contact your admin';
    }

    get labelUploadLicense() {
        return this.isHebrew ? 'העלאת רישיון סוכן' : 'Upload Agent License';
    }

    get labelLicenseUploadedTitle() {
        return this.isHebrew ? 'הצלחה' : 'Success';
    }

    get labelLicenseUploadedMessage() {
        return this.isHebrew
            ? 'הרישיון הועלה בהצלחה.'
            : 'License uploaded successfully.';
    }

    get labelLicenseUploadFailedTitle() {
        return this.isHebrew ? 'העלאה נכשלה' : 'Upload failed';
    }

    get labelGenericError() {
        return this.isHebrew
            ? 'אירעה שגיאה בלתי צפויה.'
            : 'An unexpected error occurred.';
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

    get labelReplaceLicenseTitle() {
        return this.isHebrew
            ? 'החלפת רישיון קיים'
            : 'Replace existing license?';
    }

    get labelReplaceLicenseText() {
        const linkHtml = this.licenseDocumentId
            ? ` <a href="/lightning/r/ContentDocument/${this.licenseDocumentId}/view" target="_blank">${
                  this.isHebrew ? 'צפה ברישיון הנוכחי' : 'View current license'
              }</a>.`
            : '';
        return this.isHebrew
            ? 'כבר קיים רישיון סוכנות שהועלה.' +
                  linkHtml +
                  ' העלאת קובץ חדש תחליף את הרישיון הנוכחי. הקובץ הקודם יישאר ברשימת הקבצים של הסוכנות עד שמנהל ימחק אותו ידנית. להמשיך?'
            : 'A license file is already on record.' +
                  linkHtml +
                  " Uploading a new file will replace the current one as the active license. The previous file will remain in the agency's Files list until an admin deletes it manually. Continue?";
    }

    /**
     * Computed property to determine if the main action button should be disabled
     * Button is disabled if:
     * - Agent license file is not uploaded
     * - Power of Attorney (Appendix B) is not signed
     * - No policies received from Har Habitoh
     * - There's already an active insurance company request
     */
    get isButtonDisabled() {
        return (
            !this.hasLicenseFile ||
            !this.isPoaSigned ||
            !this.hasHarHabitohPolicy ||
            this.hasActiveRequest
        );
    }

    // UI Computed Properties
    get poaStepClass() {
        return `step-card ${this.isPoaSigned ? 'completed' : 'action-required'}`;
    }

    get poaIconName() {
        return this.isPoaSigned ? 'utility:check' : 'utility:close';
    }

    get poaIconVariant() {
        return this.isPoaSigned ? 'success' : 'error';
    }

    get poaStatusText() {
        if (this.isPoaSigned) return this.isHebrew ? 'הושלם' : 'Completed';
        return this.isHebrew ? 'ממתין' : 'Pending';
    }

    get hasNoLicenseFile() {
        return !this.hasLicenseFile;
    }

    get licenseStepClass() {
        return `step-card ${this.hasLicenseFile ? 'completed' : 'action-required'}`;
    }

    get licenseIconName() {
        return this.hasLicenseFile ? 'utility:check' : 'utility:warning';
    }

    get licenseIconVariant() {
        return this.hasLicenseFile ? 'success' : 'warning';
    }

    get licenseStatusText() {
        if (this.hasLicenseFile) return this.isHebrew ? 'הושלם' : 'Completed';
        return this.isHebrew ? 'נדרשת פעולה' : 'Action Required';
    }

    get licenseStatusLabel() {
        return this.hasLicenseFile
            ? this.label.AGENT_LICENSE_UPLOADED_STATUS
            : this.label.AGENT_LICENSE_NOT_UPLOADED_STATUS;
    }

    get actionButtonLabel() {
        return this.hasActiveRequest
            ? this.isHebrew
                ? 'הבקשה לקבלת מוצרים מחברות הביטוח נשלחה בהצלחה'
                : 'Request sent successfully'
            : this.isHebrew
              ? 'קבלת מוצרים מחברות הביטוח'
              : 'Get products from insurance companies';
    }

    get actionButtonClass() {
        return this.hasActiveRequest
            ? 'action-button action-button_sent'
            : 'action-button';
    }

    get harHabitohStepClass() {
        return `step-card ${this.hasHarHabitohPolicy ? 'completed' : 'action-required'}`;
    }

    get harHabitohIconName() {
        return this.hasHarHabitohPolicy ? 'utility:check' : 'utility:close';
    }

    get harHabitohIconVariant() {
        return this.hasHarHabitohPolicy ? 'success' : 'error';
    }

    get harHabitohStatusText() {
        if (this.hasHarHabitohPolicy)
            return this.isHebrew ? 'הושלם' : 'Completed';
        return this.isHebrew ? 'ממתין' : 'Pending';
    }

    get harHabitohStatusLabel() {
        return this.isHebrew
            ? 'פוליסות מהר הביטוח'
            : 'Policies from Har Habitoh';
    }

    get labelHarHabitohReceived() {
        return this.isHebrew
            ? 'התקבלו פוליסות מהר הביטוח.'
            : 'Policies received from Har Habitoh.';
    }

    get labelHarHabitohMissing() {
        return this.isHebrew
            ? 'נדרשת קבלת מידע מהר הביטוח.'
            : 'Har Habitoh data retrieval required.';
    }

    // Debug panel computed properties
    get debugLicenseLabel() {
        return `License: ${this.hasLicenseFile ? 'ON' : 'OFF'}`;
    }

    get debugLicenseVariant() {
        return this.hasLicenseFile ? 'success' : 'neutral';
    }

    get debugPoaLabel() {
        return `Appendix B: ${this.isPoaSigned ? 'ON' : 'OFF'}`;
    }

    get debugPoaVariant() {
        return this.isPoaSigned ? 'success' : 'neutral';
    }

    get debugHarHabitohLabel() {
        return `Har Habitoh: ${this.hasHarHabitohPolicy ? 'ON' : 'OFF'}`;
    }

    get debugHarHabitohVariant() {
        return this.hasHarHabitohPolicy ? 'success' : 'neutral';
    }

    // Public property (must keep for managed package compatibility)
    @api
    get acceptedFormats() {
        return ['.pdf', '.png'];
    }

    @wire(checkPowerOfAttorney, { recordId: '$recordId' })
    checkPoa(result) {
        this._wiredPoaResult = result;
        const { data, error } = result;
        if (data) {
            this.isPoaSigned = data.exist && data.signed;
            this.isPoaSignedNoFile = data.signedNoFile === true;
        } else if (error) {
            console.error(error);
        }
    }

    @wire(getAgencyDetails)
    wiredAgencyDetails(result) {
        this._wiredAgencyResult = result;
        const { data, error } = result;
        if (data !== undefined) {
            if (data && data.account) {
                this.accountId = data.account.Id;
                this.agencyName = data.account.Name;
                this.hasLicenseFile =
                    data.account.ProFin__Has_Agent_License_File__c || false;
                this.licenseDocumentId =
                    data.account.ProFin__Agent_License_File_Id__c;
            } else if (data && data.errorCode === 'NO_VAT') {
                this.hasNoVat = true;
            } else {
                this.hasNoAgencyAccount = true;
            }
            this.dataLoaded = true;
        } else if (error) {
            console.error('Error in fetching agency details:', error);
            this.dataLoaded = true;
        }
    }

    /**
     * Wire service to check if there's an active insurance company request
     * An active request is one with any status except 'Failed'
     */
    @wire(hasActiveInsuranceRequest, { recordId: '$recordId' })
    wiredActiveRequest(result) {
        this._wiredActiveRequestResult = result;
        const { data, error } = result;
        if (data !== undefined) {
            this.hasActiveRequest = data;
        } else if (error) {
            console.error('Error checking active request:', error);
            this.hasActiveRequest = false;
        }
    }

    @wire(hasHarHabitohPolicies, { recordId: '$recordId' })
    wiredHarHabitohPolicies(result) {
        this._wiredHarHabitohResult = result;
        const { data, error } = result;
        if (data !== undefined) {
            this.hasHarHabitohPolicy = data;
        } else if (error) {
            console.error('Error checking Har Habitoh policies:', error);
            this.hasHarHabitohPolicy = false;
        }
    }

    // Open upload modal — confirms first if a license already exists
    async openUploadModal() {
        if (this.hasNoAgencyAccount) {
            this.showNotification(
                this.isHebrew ? 'שגיאה' : 'Error',
                this.labelNoAgencyAccount,
                'error'
            );
            return;
        }
        if (this.hasLicenseFile) {
            const isConfirmed = await ConfirmModal.open({
                modalParams: {
                    title: this.labelReplaceLicenseTitle,
                    text: this.labelReplaceLicenseText,
                    acceptLabel: this.isHebrew ? 'המשך' : 'Continue',
                    declineLabel: this.isHebrew ? 'ביטול' : 'Cancel'
                }
            });
            if (!isConfirmed) {
                return;
            }
        }
        this.showUploadModal = true;
    }

    // Close upload modal
    closeUploadModal() {
        this.showUploadModal = false;
        this.uploadErrorMessage = null;
    }

    // Debug toggle methods
    toggleDebugLicense() {
        this.hasLicenseFile = !this.hasLicenseFile;
    }

    toggleDebugPoa() {
        this.isPoaSigned = !this.isPoaSigned;
    }

    toggleDebugHarHabitoh() {
        this.hasHarHabitohPolicy = !this.hasHarHabitohPolicy;
    }

    // Handle license file uploaded via lightning-file-upload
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
                accountId: this.accountId,
                contentDocumentId: file.documentId
            });
            this.showNotification(
                this.labelLicenseUploadedTitle,
                this.labelLicenseUploadedMessage,
                'success'
            );
            this.showUploadModal = false;
            // refreshApex invalidates the wire cache and re-fetches from the server
            await refreshApex(this._wiredAgencyResult);
        } catch (e) {
            // Apex threw AuraHandledException — surface the actual server message
            // in the inline error block. No toast — the inline block is persistent.
            this.uploadErrorMessage =
                (e && e.body && e.body.message) || this.labelGenericError;
            // Modal stays open with inline error visible for the user to retry or close
        }
    }

    dismissUploadError() {
        this.uploadErrorMessage = null;
    }

    async sendEmailToInsuranceCompanies() {
        const confirmText = this.isHebrew
            ? 'האם אתה בטוח שברצונך לשלוח את הבקשה לקבלת מוצרים מחברות הביטוח?'
            : 'Are you sure you want to send the request to get products from insurance companies?';

        const isConfirmed = await ConfirmModal.open({
            modalParams: {
                title: this.isHebrew ? 'אישור שליחת בקשה' : 'Confirm Request',
                text: confirmText,
                acceptLabel: this.isHebrew ? 'אישור' : 'Confirm',
                declineLabel: this.isHebrew ? 'ביטול' : 'Cancel'
            }
        });

        if (!isConfirmed) return;

        sendDataToInsuranceCompanies({
            recordId: this.recordId,
            licenseDocumentId: this.licenseDocumentId
        })
            .then(() => {
                // Immediately set hasActiveRequest to true (optimistic UI update)
                // This prevents duplicate requests without waiting for server refresh
                this.hasActiveRequest = true;

                this.showNotification(
                    INSURANCE_COMPANIES_SUCCESS_MESSAGE,
                    EXTERNALREQUESTEVENTMESSAGE,
                    'success'
                );
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);

                // Refresh active request check to sync with server state
                refreshApex(this._wiredActiveRequestResult);
            })
            .catch((error) => {
                this.showNotification('Error', error.body.message, 'error');
            });
    }

    showNotification(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }
}