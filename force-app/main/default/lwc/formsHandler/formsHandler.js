import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createFormProcess from '@salesforce/apex/FormsController.createFormProcess';
import getFormProcessStatus from '@salesforce/apex/FormsController.getFormProcessStatus';

export default class FormsHandler extends LightningElement {
    pollingInterval;
    maxPollingAttempts = 60; // 60 attempts * 2 seconds = 2 minutes max
    pollingAttempts = 0;
    formProcessId;

    // Modal state
    @track showProgressModal = false;
    @track progressMessage = 'מתחיל תהליך...';
    @track statusLabel = 'חדש';
    @track errorMessage = '';
    @track isPolling = false;
    @track isCompleted = false;

    /**
     * Get button label based on state
     */
    get buttonLabel() {
        return this.isCompleted ? 'סגור' : 'ביטול';
    }

    @api
    async startProcess(operationId) {
        try {
            console.log(
                '[FormsHandler] startProcess called with operationId:',
                operationId
            );

            // Show modal
            this.showProgressModal = true;
            this.isPolling = true;
            this.isCompleted = false;
            this.progressMessage = 'יוצר בקשה לטופס...';
            this.statusLabel = 'מתחיל';
            this.errorMessage = '';

            // Call FormsController to create form process (async)
            console.log('[FormsHandler] Calling createFormProcess...');
            this.formProcessId = await createFormProcess({
                operationId: operationId
            });
            console.log(
                '[FormsHandler] Form Process created successfully, ID:',
                this.formProcessId
            );

            // Update progress
            this.progressMessage = 'בודק סטטוס...';

            // Start polling for completion
            console.log('[FormsHandler] Starting polling...');
            this.pollFormProcess(this.formProcessId);
        } catch (error) {
            console.error('[FormsHandler] ERROR in startProcess:', error);
            console.error(
                '[FormsHandler] Error details:',
                JSON.stringify(error, null, 2)
            );
            const errorMessage =
                error.body?.message ||
                error.message ||
                'Unknown error occurred';

            this.isPolling = false;
            this.isCompleted = true;
            this.errorMessage = errorMessage;
            this.progressMessage = 'שגיאה ביצירת הבקשה';
            this.statusLabel = 'שגיאה';

            // Dispatch error event
            this.dispatchEvent(
                new CustomEvent('error', {
                    detail: { message: errorMessage }
                })
            );
        }
    }

    /**
     * Poll Form_Process__c record until completed or error
     */
    async pollFormProcess(formProcessId) {
        console.log(
            '[FormsHandler] pollFormProcess started for ID:',
            formProcessId
        );
        this.pollingAttempts = 0;

        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this.pollingInterval = setInterval(async () => {
            try {
                this.pollingAttempts++;
                this.progressMessage = `בודק סטטוס... ${this.pollingAttempts}/${this.maxPollingAttempts}`;
                console.log(
                    `[FormsHandler] Poll attempt ${this.pollingAttempts}/${this.maxPollingAttempts}`
                );

                // Query Form Process record via Apex
                const formProcess = await getFormProcessStatus({
                    formProcessId: formProcessId
                });

                // Fields come back with namespace prefix in subscriber org
                const status =
                    formProcess.ProFin__Status__c || formProcess.Status__c;
                const formUrl =
                    formProcess.ProFin__Form_URL__c || formProcess.Form_URL__c;
                const errorMessage =
                    formProcess.ProFin__Error_Message__c ||
                    formProcess.Error_Message__c;

                // Update status label
                this.statusLabel = this.getStatusLabel(status);

                console.log('[FormsHandler] Form Process retrieved:', {
                    Id: formProcess.Id,
                    Status: status,
                    FormURL: formUrl,
                    ErrorMessage: errorMessage
                });

                if (status === 'Completed' && formUrl) {
                    // Success!
                    console.log(
                        '[FormsHandler] ✅ SUCCESS! Status=Completed, opening URL:',
                        formUrl
                    );
                    this.stopPolling();
                    this.isPolling = false;
                    this.isCompleted = true;
                    this.progressMessage = 'הטופס נוצר בהצלחה!';

                    // Dispatch success event
                    this.dispatchEvent(
                        new CustomEvent('complete', {
                            detail: { formUrl: formUrl }
                        })
                    );

                    // Just close the modal - parent will handle opening the form
                    // eslint-disable-next-line @lwc/lwc/no-async-operation
                    setTimeout(() => {
                        this.showProgressModal = false;
                    }, 1000);
                } else if (status === 'Error') {
                    // Error occurred
                    console.log(
                        '[FormsHandler] ❌ ERROR from backend:',
                        errorMessage
                    );
                    this.stopPolling();
                    this.isPolling = false;
                    this.isCompleted = true;
                    this.errorMessage = errorMessage || 'יצירת הטופס נכשלה';
                    this.progressMessage = 'שגיאה בתהליך';

                    // Dispatch error event
                    this.dispatchEvent(
                        new CustomEvent('error', {
                            detail: { message: errorMessage }
                        })
                    );
                } else if (this.pollingAttempts >= this.maxPollingAttempts) {
                    // Timeout
                    console.log(
                        '[FormsHandler] ⏱️ TIMEOUT after',
                        this.maxPollingAttempts,
                        'attempts. Status still:',
                        status
                    );
                    this.stopPolling();
                    this.isPolling = false;
                    this.isCompleted = true;
                    this.errorMessage =
                        'הזמן הקצוב לתהליך הסתיים. אנא בדוק את טבלת תהליכי הטפסים.';
                    this.progressMessage = 'תם זמן ההמתנה';

                    // Dispatch timeout event
                    this.dispatchEvent(
                        new CustomEvent('error', {
                            detail: { message: this.errorMessage }
                        })
                    );
                } else {
                    console.log(
                        '[FormsHandler] ⏳ Still waiting... Status:',
                        status
                    );
                }
            } catch (error) {
                console.error('[FormsHandler] ❌ Polling error:', error);
                console.error(
                    '[FormsHandler] Error details:',
                    JSON.stringify(error, null, 2)
                );
                this.stopPolling();
                this.isPolling = false;
                this.isCompleted = true;
                this.progressMessage = 'שגיאה בבדיקת סטטוס';
                this.errorMessage =
                    'שגיאה בבדיקת סטטוס: ' +
                    (error.body?.message || error.message);

                // Dispatch error event
                this.dispatchEvent(
                    new CustomEvent('error', {
                        detail: { message: this.errorMessage }
                    })
                );
            }
        }, 2000); // Poll every 2 seconds
    }

    /**
     * Stop polling interval
     */
    stopPolling() {
        if (this.pollingInterval) {
            clearInterval(this.pollingInterval);
            this.pollingInterval = null;
        }
    }

    /**
     * Handle abort button click
     */
    handleAbort() {
        console.log('[FormsHandler] User clicked abort/close button');

        // If completed (error or success), just close modal
        if (this.isCompleted) {
            console.log('[FormsHandler] Closing modal (already completed)');
            this.showProgressModal = false;
            return;
        }

        // Otherwise, abort the polling process
        console.log('[FormsHandler] Aborting polling process');
        this.stopPolling();
        this.isPolling = false;
        this.isCompleted = true;
        this.progressMessage = 'התהליך בוטל על ידי המשתמש';
        this.statusLabel = 'בוטל';

        // Dispatch abort event
        this.dispatchEvent(
            new CustomEvent('abort', {
                detail: { formProcessId: this.formProcessId }
            })
        );

        // Close modal after short delay
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            this.showProgressModal = false;
        }, 1500);
    }

    /**
     * Get Hebrew label for status
     */
    getStatusLabel(status) {
        const statusMap = {
            New: 'חדש',
            Completed: 'הושלם',
            Error: 'שגיאה'
        };
        return statusMap[status] || status;
    }

    /**
     * Show toast notification
     */
    showToast(title, message, variant) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(evt);
    }

    /**
     * Cleanup on component destroy
     */
    disconnectedCallback() {
        this.stopPolling();
    }
}