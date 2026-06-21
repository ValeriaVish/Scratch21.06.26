import { LightningElement, api, wire, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { subscribe, unsubscribe, onError } from 'lightning/empApi';
import { refreshApex } from '@salesforce/apex';
import getCarriersWithFiles from '@salesforce/apex/ThirdPartyReceivedPoliciesController.getCarriersWithFiles';

export default class ThirdPartyReceivedPolicies extends NavigationMixin(
    LightningElement
) {
    @api recordId; // Contact record ID from record page context

    @track carriers = [];
    @track selectedCarrierId;
    @track directionClass = 'rtl';
    @track isHebrew = true;
    @track isLoading = false;
    @track error;

    // Store wire result for refreshApex
    wiredCarriersResult;

    // Platform event subscription
    subscription = null;
    channelName = '/event/ProFin__Insurance_Files_Received__e';

    // Wire the Apex method
    @wire(getCarriersWithFiles, { recordId: '$recordId' })
    wiredCarriers(result) {
        // Store the full wire result for refreshApex
        this.wiredCarriersResult = result;

        const { error, data } = result;
        this.isLoading = true;

        if (data) {
            // Auto-select first carrier BEFORE mapping button classes
            if (data.length > 0 && !this.selectedCarrierId) {
                this.selectedCarrierId = data[0].carrierId;
            }

            this.carriers = data.map((carrier) => ({
                ...carrier,
                hasLogo: carrier.logoResourceName ? true : false,
                logoUrl: carrier.logoResourceName
                    ? `/resource/${carrier.logoResourceName}`
                    : null,
                buttonClass: this.getCarrierButtonClass(carrier.carrierId)
            }));

            this.error = undefined;
            this.isLoading = false;
        } else if (error) {
            this.error =
                error.body?.message ||
                error.message ||
                'Error loading policy documents';
            this.carriers = [];
            this.isLoading = false;
        }
    }

    // Lifecycle hooks for platform event subscription
    connectedCallback() {
        this.setDirectionBasedOnLang();
        this.subscribeToEvent();
        this.registerErrorListener();
    }

    setDirectionBasedOnLang() {
        const userLang = document.documentElement.getAttribute('lang');
        this.directionClass = ['ar', 'he'].includes(userLang.substring(0, 2))
            ? 'rtl'
            : 'ltr';
        this.isHebrew = this.directionClass === 'rtl';
    }

    disconnectedCallback() {
        this.unsubscribeFromEvent();
    }

    // Subscribe to platform event
    subscribeToEvent() {
        const messageCallback = (response) => {
            console.log('Platform event received:', JSON.stringify(response));

            // Check if the event is for this record
            if (response.data && response.data.payload) {
                // Use namespace-prefixed field names (ProFin__Record_Id__c)
                const eventRecordId =
                    response.data.payload.ProFin__Record_Id__c;
                console.log('Event ProFin__Record_Id__c:', eventRecordId);
                console.log('Component recordId:', this.recordId);

                // Case-insensitive comparison for Salesforce IDs (both 15 and 18 char variants)
                if (eventRecordId && this.recordId) {
                    const eventIdNormalized = String(eventRecordId)
                        .substring(0, 15)
                        .toUpperCase();
                    const componentIdNormalized = String(this.recordId)
                        .substring(0, 15)
                        .toUpperCase();

                    if (eventIdNormalized === componentIdNormalized) {
                        console.log(
                            'Platform event matches current recordId - refreshing data'
                        );

                        // Add small delay to ensure database transaction is fully committed
                        // eslint-disable-next-line @lwc/lwc/no-async-operation
                        setTimeout(() => {
                            // Refresh the data using refreshApex
                            if (this.wiredCarriersResult) {
                                console.log('Calling refreshApex...');
                                refreshApex(this.wiredCarriersResult)
                                    .then(() => {
                                        console.log(
                                            '✅ Data refreshed successfully!'
                                        );
                                    })
                                    .catch((error) => {
                                        console.error(
                                            '❌ Error refreshing data:',
                                            error
                                        );
                                        // Fallback: force component to re-render by toggling loading state
                                        this.isLoading = true;
                                        // eslint-disable-next-line @lwc/lwc/no-async-operation
                                        setTimeout(() => {
                                            this.isLoading = false;
                                        }, 100);
                                    });
                            } else {
                                console.warn(
                                    '⚠️ wiredCarriersResult is not available yet'
                                );
                            }
                        }, 500); // 500ms delay to ensure DB commit
                    } else {
                        console.log(
                            'Event is for different record - ignoring (event: ' +
                                eventIdNormalized +
                                ', component: ' +
                                componentIdNormalized +
                                ')'
                        );
                    }
                }
            }
        };

        // Subscribe to the platform event channel
        subscribe(this.channelName, -1, messageCallback)
            .then((response) => {
                this.subscription = response;
                console.log(
                    'Successfully subscribed to platform event:',
                    this.channelName
                );
                console.log('Subscription details:', JSON.stringify(response));
            })
            .catch((error) => {
                console.error('Error subscribing to platform event:', error);
            });
    }

    // Unsubscribe from platform event
    unsubscribeFromEvent() {
        if (this.subscription) {
            unsubscribe(this.subscription, () => {
                this.subscription = null;
            });
        }
    }

    // Register error listener for platform events
    registerErrorListener() {
        onError((error) => {
            console.error('Platform event error:', error);
        });
    }

    // Computed property for container classes
    get containerClass() {
        return `policy-documents-wrapper ${this.directionClass}`;
    }

    get labelNoPolicyDocuments() {
        return this.isHebrew ? 'אין מסמכי פוליסה' : 'No Policy Documents';
    }

    get labelNoFilesFoundForCarriers() {
        return this.isHebrew
            ? 'לא נמצאו קבצים עבור חברות ביטוח'
            : 'No files found for insurance companies';
    }

    get labelNoDocumentsUploaded() {
        return this.isHebrew
            ? 'לא הועלו מסמכים מחברות הביטוח'
            : 'No documents uploaded from insurance companies';
    }

    get labelPolicyCopies() {
        return this.isHebrew ? 'העתקי פוליסות' : 'Policy Copies';
    }

    get labelInsuranceCompanies() {
        return this.isHebrew ? 'חברות ביטוח' : 'Insurance Companies';
    }

    get labelDocumentName() {
        return this.isHebrew ? 'שם מסמך' : 'Document Name';
    }

    get labelType() {
        return this.isHebrew ? 'סוג' : 'Type';
    }

    get labelDate() {
        return this.isHebrew ? 'תאריך' : 'Date';
    }

    get labelAction() {
        return this.isHebrew ? 'פעולה' : 'Action';
    }

    get labelDownload() {
        return this.isHebrew ? 'הורדה' : 'Download';
    }

    // Check if we have no data
    get hasNoData() {
        return !this.isLoading && !this.error && this.carriers.length === 0;
    }

    // Check if selected carrier has no files
    get isTableEmpty() {
        return (
            !this.selectedCarrierFiles || this.selectedCarrierFiles.length === 0
        );
    }

    // Get files for selected carrier with formatted data
    get selectedCarrierFiles() {
        const carrier = this.carriers.find(
            (c) => c.carrierId === this.selectedCarrierId
        );

        if (!carrier || !carrier.files) {
            return [];
        }

        return carrier.files.map((file) => ({
            ...file,
            formattedDate: this.formatDate(file.createdDate),
            typeDisplay: file.fileExtension
                ? file.fileExtension.toUpperCase()
                : 'FILE',
            iconName: this.getFileIcon(file.fileExtension),
            iconClass: this.getIconClass(file.fileExtension),
            previewUrl: `/sfc/servlet.shepherd/document/download/${file.contentDocumentId}?operationContext=S1`,
            downloadUrl: `/sfc/servlet.shepherd/document/download/${file.contentDocumentId}`
        }));
    }

    // Handle carrier selection
    handleCarrierSelect(event) {
        const carrierId = event.currentTarget.dataset.id;
        this.selectedCarrierId = carrierId;

        // Update button classes
        this.carriers = this.carriers.map((carrier) => ({
            ...carrier,
            buttonClass: this.getCarrierButtonClass(carrier.carrierId)
        }));
    }

    // Handle logo loading error - fallback to showing no logo
    handleLogoError(event) {
        const carrierId = event.currentTarget.dataset.id;

        // Update the carrier to hide the broken logo
        this.carriers = this.carriers.map((carrier) => {
            if (carrier.carrierId === carrierId) {
                return {
                    ...carrier,
                    hasLogo: false,
                    logoUrl: null
                };
            }
            return carrier;
        });
    }

    // Get button class for carrier (selected vs unselected)
    getCarrierButtonClass(carrierId) {
        const baseClass = 'carrier-button';
        return carrierId === this.selectedCarrierId
            ? `${baseClass} selected`
            : baseClass;
    }

    // Handle file download
    handleDownload(event) {
        const contentDocumentId = event.currentTarget.dataset.id;
        const downloadUrl = `/sfc/servlet.shepherd/document/download/${contentDocumentId}`;

        // Create temporary anchor element for direct download (no new tab)
        const link = document.createElement('a');
        link.href = downloadUrl;
        link.download = ''; // Triggers download instead of navigation
        link.style.display = 'none';
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }

    // Handle document preview
    handleDocumentClick(event) {
        event.preventDefault();
        const contentDocumentId = event.currentTarget.dataset.id;

        this[NavigationMixin.Navigate]({
            type: 'standard__namedPage',
            attributes: {
                pageName: 'filePreview'
            },
            state: {
                selectedRecordId: contentDocumentId
            }
        });
    }

    // Format date to MM/DD/YYYY
    formatDate(dateValue) {
        if (!dateValue) return '';

        const date = new Date(dateValue);
        const month = String(date.getMonth() + 1).padStart(2, '0');
        const day = String(date.getDate()).padStart(2, '0');
        const year = date.getFullYear();

        return `${month}/${day}/${year}`;
    }

    // Get SLDS icon name based on file extension
    getFileIcon(extension) {
        if (!extension) return 'doctype:attachment';

        const ext = extension.toLowerCase();

        // PDF files
        if (ext === 'pdf') {
            return 'doctype:pdf';
        }

        // Excel files
        if (ext === 'xlsx' || ext === 'xls' || ext === 'csv') {
            return 'doctype:excel';
        }

        // Word files
        if (ext === 'doc' || ext === 'docx') {
            return 'doctype:word';
        }

        // Image files
        if (ext === 'png' || ext === 'jpg' || ext === 'jpeg' || ext === 'gif') {
            return 'doctype:image';
        }

        // Default
        return 'doctype:attachment';
    }

    // Get logo URL for a carrier
    getLogoUrl(logoResourceName) {
        if (!logoResourceName) return null;

        // Build static resource URL - works in both scratch org and subscriber org
        return `/resource/${logoResourceName}`;
    }

    // Get icon class for styling
    getIconClass(extension) {
        if (!extension) return 'icon-default';

        const ext = extension.toLowerCase();

        if (ext === 'pdf') {
            return 'icon-pdf';
        }

        if (ext === 'xlsx' || ext === 'xls' || ext === 'csv') {
            return 'icon-excel';
        }

        return 'icon-default';
    }
}