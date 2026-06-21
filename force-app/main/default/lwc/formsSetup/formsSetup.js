import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getSetupStatus from '@salesforce/apex/FormsSetupController.getSetupStatus';
import connectFormsAgency from '@salesforce/apex/FormsSetupController.connectFormsAgency';
import saveSlug from '@salesforce/apex/FormsSetupController.saveSlug';
import completeSetup from '@salesforce/apex/FormsSetupController.completeSetup';

export default class FormsSetup extends LightningElement {
    @track status = {};
    @track isLoading = true;
    @track isConnecting = false;
    @track isSavingSlug = false;
    @track isCompletingSetup = false;
    @track connectionResult = null;
    @track slugInput = '';

    connectedCallback() {
        this.loadStatus();
    }

    async loadStatus() {
        this.isLoading = true;
        try {
            this.status = await getSetupStatus();
            // Prefill from saved slug; otherwise the environment-derived suggestion.
            this.slugInput =
                this.status?.slug || this.status?.suggestedSlug || '';
        } catch (error) {
            this.status = {
                error: error.body?.message || 'שגיאה בטעינת הסטטוס'
            };
        }
        this.isLoading = false;
    }

    handleSlugChange(event) {
        this.slugInput = event.target.value;
    }

    async handleSaveSlug() {
        this.isSavingSlug = true;
        try {
            const result = await saveSlug({ slug: this.slugInput });
            if (result.success) {
                this.status = { ...this.status, slug: result.slug };
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'נשמר',
                        message: result.message || 'ה-Slug נרשם בהצלחה',
                        variant: 'success'
                    })
                );
            } else {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'שגיאה בשמירה',
                        message: result.error || 'שגיאה לא ידועה',
                        variant: 'error',
                        mode: 'sticky'
                    })
                );
            }
        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה בשמירה',
                    message: error.body?.message || 'שגיאה בתקשורת',
                    variant: 'error',
                    mode: 'sticky'
                })
            );
        }
        this.isSavingSlug = false;
    }

    async handleCompleteSetup() {
        this.isCompletingSetup = true;
        try {
            const result = await completeSetup();
            if (result.success) {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'הרשאות הוגדרו',
                        message: result.message || 'ה-Guest User הוסמך',
                        variant: 'success'
                    })
                );
                await this.loadStatus();
            } else {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'שגיאה בהשלמת ההגדרה',
                        message: result.error || 'שגיאה לא ידועה',
                        variant: 'error',
                        mode: 'sticky'
                    })
                );
            }
        } catch (error) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה בהשלמת ההגדרה',
                    message: error.body?.message || 'שגיאה בתקשורת',
                    variant: 'error',
                    mode: 'sticky'
                })
            );
        }
        this.isCompletingSetup = false;
    }

    async handleConnect() {
        this.isConnecting = true;
        this.connectionResult = null;
        try {
            this.connectionResult = await connectFormsAgency();
            if (this.connectionResult.success) {
                await this.loadStatus();
            }
        } catch (error) {
            this.connectionResult = {
                success: false,
                error: error.body?.message || 'שגיאה בחיבור'
            };
        }
        this.isConnecting = false;
    }

    get siteActive() {
        return this.status?.siteActive === true;
    }

    get hasApiEndpoint() {
        return !!this.status?.apiEndpoint;
    }

    get showSuccess() {
        return this.connectionResult?.success === true;
    }

    get showError() {
        return this.connectionResult?.success === false;
    }

    get formsUrl() {
        return `https://produtivefinance-forms.vercel.app/a/${this.status?.slug || ''}`;
    }

    get connectDisabled() {
        return !this.siteActive || this.isConnecting || !this.status?.slug;
    }

    get needsCompleteSetup() {
        return this.siteActive && this.status?.guestPermissionReady === false;
    }

    get saveSlugDisabled() {
        if (this.isSavingSlug) return true;
        const current = (this.status?.slug || '').trim();
        const next = (this.slugInput || '').trim();
        // Allow saving when slug hasn't been saved yet (current is empty) even if input matches the suggestion.
        if (!current) return next === '';
        return next === '' || next === current;
    }
}