import { LightningElement, api, track, wire } from 'lwc';
import getUserSettings from '@salesforce/apex/UserSettingsController.getUserSettings';
import saveUserSettings from '@salesforce/apex/UserSettingsController.saveUserSettings';
import getLicenseFile from '@salesforce/apex/UserSettingsController.getLicenseFile';
import deleteLicenseFile from '@salesforce/apex/UserSettingsController.deleteLicenseFile';
import getProfitCenterStatus from '@salesforce/apex/UserSettingsController.getProfitCenterStatus';
import linkProfitCenter from '@salesforce/apex/UserSettingsController.linkProfitCenter';
import getAgencyAccounts from '@salesforce/apex/UserSettingsController.getAgencyAccounts';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import USER_ID from '@salesforce/user/Id';

export default class UserSettings extends LightningElement {
    @api label;
    @track isExpanded = false;
    @track isEditing = false;
    @track isSaving = false;
    @track userData = {};
    @track formData = {};
    @track licenseFile = null;
    @track showUpload = true;
    @track profitCenter = { status: 'loading', message: 'טוען...' };
    @track agencyOptions = [];
    wiredResult;

    get userId() {
        return USER_ID;
    }
    get acceptedFormats() {
        return ['.pdf', '.png', '.jpg', '.jpeg'];
    }
    get hasLicenseFile() {
        return this.licenseFile !== null;
    }
    get licenseFileName() {
        return this.licenseFile?.Title || '';
    }
    get licenseFileDate() {
        return this.licenseFile?.CreatedDate
            ? new Date(this.licenseFile.CreatedDate).toLocaleDateString('he-IL')
            : '';
    }

    connectedCallback() {
        this.loadLicenseFile();
        this.loadProfitCenter();
        this.loadAgencies();
    }

    async loadAgencies() {
        try {
            const accounts = await getAgencyAccounts();
            this.agencyOptions = accounts.map((a) => ({
                label: a.Name + ' (' + a.Vat_Number__c + ')',
                value: a.Id
            }));
        } catch {
            this.agencyOptions = [];
        }
    }

    async loadProfitCenter() {
        try {
            this.profitCenter = await getProfitCenterStatus();
        } catch {
            this.profitCenter = { status: 'error', message: 'שגיאה בטעינה' };
        }
    }

    get profitCenterConnected() {
        return this.profitCenter.status === 'connected';
    }
    get profitCenterStatusLabel() {
        return this.profitCenterConnected ? this.profitCenter.name : 'לא משויך';
    }

    async handleProfitCenterChange(event) {
        const recordId = event.detail.value;
        if (!recordId) return;
        try {
            await linkProfitCenter({ accountId: recordId });
            await refreshApex(this.wiredResult);
            await this.loadProfitCenter();
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שויך בהצלחה',
                    message: 'מרכז הרווח עודכן',
                    variant: 'success'
                })
            );
        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה',
                    message: error.body?.message || 'שגיאה בשיוך',
                    variant: 'error'
                })
            );
        }
    }

    async loadLicenseFile() {
        try {
            this.licenseFile = await getLicenseFile();
            this.showUpload = this.licenseFile === null;
        } catch {
            this.licenseFile = null;
            this.showUpload = true;
        }
    }

    handleUploadFinished(event) {
        const uploadedFiles = event.detail.files;
        if (uploadedFiles.length > 0) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'הועלה בהצלחה',
                    message: 'רישיון הסוכן הועלה',
                    variant: 'success'
                })
            );
            this.loadLicenseFile();
        }
    }

    async handleRemoveLicense() {
        try {
            await deleteLicenseFile();
            this.licenseFile = null;
            this.showUpload = true;
        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה',
                    message: error.body?.message || 'שגיאה במחיקת הקובץ',
                    variant: 'error'
                })
            );
        }
    }

    @wire(getUserSettings)
    wiredUser(result) {
        this.wiredResult = result;
        if (result.data) {
            this.userData = result.data;
            this.formData = {
                agencyVat: result.data.ProFin__Agency_Vat_Number__c || '',
                city: result.data.ProFin__Mislaka_City__c || '',
                street: result.data.ProFin__Mislaka_Street__c || '',
                houseNumber: result.data.ProFin__Mislaka_House_Number__c || '',
                phone: result.data.ProFin__Mislaka_Phone__c || '',
                zipCode: result.data.ProFin__Zip_Code__c || '',
                mislakaAuthorized:
                    result.data.ProFin__Mislaka_Authorized__c || false,
                harHabituchAuthorized:
                    result.data.ProFin__Har_Habituch_Authorized__c || false
            };
        }
    }

    get userName() {
        return this.userData.Name || '';
    }
    get userEmail() {
        return this.userData.Email || '';
    }
    get mislakaConnected() {
        return this.formData.mislakaAuthorized === true;
    }
    get harHabituchConnected() {
        return this.formData.harHabituchAuthorized === true;
    }
    get mislakaStatusLabel() {
        return this.mislakaConnected ? 'מחובר' : 'לא מחובר';
    }
    get harHabituchStatusLabel() {
        return this.harHabituchConnected ? 'מחובר' : 'לא מחובר';
    }
    get mislakaStatusClass() {
        return (
            'status-badge ' +
            (this.mislakaConnected ? 'status-connected' : 'status-disconnected')
        );
    }
    get harHabituchStatusClass() {
        return (
            'status-badge ' +
            (this.harHabituchConnected
                ? 'status-connected'
                : 'status-disconnected')
        );
    }

    get fields() {
        return [
            {
                key: 'agencyVat',
                label: 'מספר ע.מ / ח.פ',
                value: this.formData.agencyVat,
                icon: 'utility:company'
            },
            {
                key: 'city',
                label: 'עיר',
                value: this.formData.city,
                icon: 'utility:location'
            },
            {
                key: 'street',
                label: 'רחוב',
                value: this.formData.street,
                icon: 'utility:routing_offline'
            },
            {
                key: 'houseNumber',
                label: 'מספר בית',
                value: this.formData.houseNumber,
                icon: 'utility:home'
            },
            {
                key: 'zipCode',
                label: 'מיקוד',
                value: this.formData.zipCode,
                icon: 'utility:insert_tag_field'
            },
            {
                key: 'phone',
                label: 'טלפון',
                value: this.formData.phone,
                icon: 'utility:call'
            }
        ];
    }

    handleToggleExpand() {
        this.isExpanded = !this.isExpanded;
    }

    get expandIcon() {
        return this.isExpanded ? 'utility:chevrondown' : 'utility:chevronleft';
    }

    handleEdit() {
        this.isEditing = true;
    }

    handleCancel() {
        this.isEditing = false;
        // Reset form to saved values
        if (this.userData) {
            this.formData = {
                agencyVat: this.userData.ProFin__Agency_Vat_Number__c || '',
                city: this.userData.ProFin__Mislaka_City__c || '',
                street: this.userData.ProFin__Mislaka_Street__c || '',
                houseNumber:
                    this.userData.ProFin__Mislaka_House_Number__c || '',
                phone: this.userData.ProFin__Mislaka_Phone__c || '',
                zipCode: this.userData.ProFin__Zip_Code__c || ''
            };
        }
    }

    handleChange(event) {
        const field = event.target.dataset.field;
        this.formData = { ...this.formData, [field]: event.target.value };
    }

    async handleSave() {
        this.isSaving = true;
        try {
            const result = await saveUserSettings({
                agencyVat: this.formData.agencyVat,
                city: this.formData.city,
                street: this.formData.street,
                houseNumber: this.formData.houseNumber,
                phone: this.formData.phone,
                zipCode: this.formData.zipCode
            });
            await refreshApex(this.wiredResult);
            await this.loadProfitCenter();
            this.isEditing = false;

            if (result.profitCenterWarning) {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'נשמר - אבל שים לב',
                        message: result.profitCenterWarning,
                        variant: 'warning'
                    })
                );
            } else {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'נשמר בהצלחה',
                        message: result.profitCenterName
                            ? 'משויך ל-' + result.profitCenterName
                            : 'ההגדרות עודכנו',
                        variant: 'success'
                    })
                );
            }
        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה',
                    message: error.body?.message || 'שגיאה בשמירה',
                    variant: 'error'
                })
            );
        }
        this.isSaving = false;
    }
}