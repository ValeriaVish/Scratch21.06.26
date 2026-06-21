import { LightningElement, api, track } from 'lwc';
import { CloseActionScreenEvent } from 'lightning/actions';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';

import getEmailDefaults from '@salesforce/apex/SendEmailController.getEmailDefaults';
import sendEmail from '@salesforce/apex/SendEmailController.sendEmail';
import getRelatedFiles from '@salesforce/apex/SendEmailController.getRelatedFiles';
import getRelatedContacts from '@salesforce/apex/SendEmailController.getRelatedContacts';
import searchAllContacts from '@salesforce/apex/SendEmailController.searchAllContacts';
import getEmailTemplates from '@salesforce/apex/SendEmailController.getEmailTemplates';
import mergeEmailTemplate from '@salesforce/apex/SendEmailController.mergeEmailTemplate';
import getLastUsedTemplateId from '@salesforce/apex/SendEmailController.getLastUsedTemplateId';
import setLastUsedTemplateId from '@salesforce/apex/SendEmailController.setLastUsedTemplateId';
import getFileSizes from '@salesforce/apex/SendEmailController.getFileSizes';
import searchRecordsForLinking from '@salesforce/apex/SendEmailController.searchRecordsForLinking';

const MAX_FILE_SIZE = 25000000; // 25 MB in bytes

// Hebrew translations
const LABELS = {
    en: {
        from: 'From',
        to: 'To',
        cc: 'CC',
        bcc: 'BCC',
        subject: 'Subject',
        body: 'Body',
        send: 'Send',
        sending: 'Sending...',
        cancel: 'Cancel',
        attachments: 'Attachments',
        enterCustomAddress: 'Enter Custom Address',
        usePresetAddress: 'Use Preset Address',
        hebrewMode: 'עברית',
        englishMode: 'English',
        contacts: 'Contacts',
        relatedContacts: 'Related Contacts',
        filesFromRecord: 'Files from Record',
        filesFromAnotherRecord: 'Files from Another Record',
        searchRecordPlaceholder: 'Type at least 2 characters...',
        selectObjectType: 'Record Type',
        noRecordsFound: 'No records found',
        backToSearch: 'Back to search',
        emailTemplate: 'Email Template',
        selectTemplate: '-- Select Template --',
        loadingTemplate: 'Applying template...',
        objectApplication: 'Application',
        objectClaim: 'Claim',
        objectPolicyOperation: 'Policy Operation',
        objectContact: 'Contact',
        objectOpportunity: 'Opportunity'
    },
    he: {
        from: 'מאת',
        to: 'אל',
        cc: 'העתק',
        bcc: 'העתק מוסתר',
        subject: 'נושא',
        body: 'גוף המייל',
        send: 'שליחה',
        sending: 'בשליחה...',
        cancel: 'ביטול',
        attachments: 'צרופות',
        enterCustomAddress: 'הזנת כתובת אימייל',
        usePresetAddress: 'בחירת כתובת מוגדרת מראש',
        hebrewMode: 'עברית',
        englishMode: 'English',
        contacts: 'אנשי קשר',
        relatedContacts: 'אנשי קשר קשורים',
        filesFromRecord: 'קבצים מהרשומה',
        filesFromAnotherRecord: 'קבצים מרשומה אחרת',
        searchRecordPlaceholder: 'הזן לפחות 2 תווים...',
        selectObjectType: 'סוג רשומה',
        noRecordsFound: 'לא נמצאו רשומות',
        backToSearch: 'חזרה לחיפוש',
        emailTemplate: 'תבנית אימייל',
        selectTemplate: '-- בחר תבנית --',
        loadingTemplate: 'מחיל תבנית...',
        objectApplication: 'בקשת ביטוח',
        objectClaim: 'תביעה',
        objectPolicyOperation: 'פעולת פוליסה',
        objectContact: 'איש קשר',
        objectOpportunity: 'הזדמנות'
    }
};

const STORAGE_KEY = 'profin_email_hebrew_mode';

export default class SendEmailAction extends LightningElement {
    _recordId;

    @api
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
        this.loadEmailDefaults();
        this.loadTemplates();
        if (value) {
            this.loadRelatedFilesAndContacts();
        }
    }

    @track toAddress = '';
    @track ccAddress = '';
    @track bccAddress = '';
    @track subject = '';
    @track body = '';
    @track selectedFromAddress = '';
    @track manualFromAddress = '';
    @track useManualFrom = false;
    @track fromAddressOptions = [];
    @track attachedFiles = [];

    @track isLoading = true;
    @track isSending = false;

    // Hebrew mode
    @track isHebrewMode = false;

    // Related Files Picker
    @track relatedFiles = [];
    @track showFilesPicker = false;
    @track isLoadingFiles = false;
    @track hiddenRelatedFileIds = [];

    // External Record Files Picker
    @track showExternalFilesPicker = false;
    @track externalObjectType = 'ProFin__Life_Application__c';
    @track externalSearchTerm = '';
    @track externalSearchResults = [];
    @track isSearchingExternalRecords = false;
    @track selectedExternalRecord = null;
    @track externalRecordFiles = [];
    @track isLoadingExternalFiles = false;
    externalSearchTimeout;

    // Related Contacts Picker
    @track relatedContacts = [];
    @track showContactsPicker = false;
    @track isLoadingContacts = false;

    // Email Templates
    @track emailTemplates = [];
    @track selectedTemplateId = '';
    @track isLoadingTemplate = false;

    // Global Contact Search (To / CC)
    @track showToContactSearch = false;
    @track showCcContactSearch = false;
    @track contactSearchTerm = '';
    @track contactSearchResults = [];
    @track isSearchingContacts = false;
    contactSearchTimeout;

    fromAddressMap = new Map();

    connectedCallback() {
        // Load Hebrew mode preference from localStorage
        try {
            const savedMode = localStorage.getItem(STORAGE_KEY);
            this.isHebrewMode = savedMode === 'true';
        } catch (e) {
            console.warn('Could not access localStorage:', e);
        }
    }

    // Labels getters
    get labels() {
        return this.isHebrewMode ? LABELS.he : LABELS.en;
    }

    get labelFrom() {
        return this.labels.from;
    }
    get labelTo() {
        return this.labels.to;
    }
    get labelCc() {
        return this.labels.cc;
    }
    get labelBcc() {
        return this.labels.bcc;
    }
    get labelSubject() {
        return this.labels.subject;
    }
    get labelBody() {
        return this.labels.body;
    }
    get labelAttachments() {
        return this.labels.attachments;
    }
    get labelCancel() {
        return this.labels.cancel;
    }
    get labelContacts() {
        return this.labels.contacts;
    }
    get labelRelatedContacts() {
        return this.labels.relatedContacts;
    }
    get labelFilesFromRecord() {
        return this.labels.filesFromRecord;
    }
    get labelFilesFromAnotherRecord() {
        return this.labels.filesFromAnotherRecord;
    }
    get labelEmailTemplate() {
        return this.labels.emailTemplate;
    }

    get externalObjectTypeOptions() {
        return [
            {
                label: this.labels.objectApplication,
                value: 'ProFin__Life_Application__c'
            },
            { label: this.labels.objectClaim, value: 'ProFin__Claim__c' },
            {
                label: this.labels.objectPolicyOperation,
                value: 'ProFin__Policy_Operation__c'
            },
            { label: this.labels.objectContact, value: 'Contact' },
            { label: this.labels.objectOpportunity, value: 'Opportunity' }
        ];
    }

    get hasExternalSearchResults() {
        return (
            this.externalSearchResults && this.externalSearchResults.length > 0
        );
    }

    get hasExternalRecordSelected() {
        return this.selectedExternalRecord != null;
    }

    get hasExternalRecordFiles() {
        return this.externalRecordFiles && this.externalRecordFiles.length > 0;
    }

    get displayedExternalRecordFiles() {
        if (!this.externalRecordFiles) return [];
        const attachedIds = new Set(
            (this.attachedFiles || []).map((f) => f.documentId)
        );
        const baseRow =
            'display: flex; align-items: center; padding: 0.5rem; border: 1px solid #e5e7eb; border-radius: 4px; margin-bottom: 0.25rem; cursor: pointer;';
        return this.externalRecordFiles.map((f) => {
            const isAttached = attachedIds.has(f.contentDocumentId);
            return {
                ...f,
                isAttached,
                actionIconName: isAttached ? 'utility:check' : 'utility:add',
                actionTitle: isAttached
                    ? 'Attached — click × to remove'
                    : 'Click to attach',
                rowStyle:
                    baseRow +
                    (isAttached
                        ? ' background: #ecfdf5; border-color: #86efac;'
                        : ' background: white;')
            };
        });
    }

    get toggleLanguageLabel() {
        return this.isHebrewMode
            ? this.labels.englishMode
            : this.labels.hebrewMode;
    }

    get toggleLanguageIcon() {
        return this.isHebrewMode ? 'utility:world' : 'utility:world';
    }

    get textDirection() {
        return this.isHebrewMode ? 'rtl' : 'ltr';
    }

    get textAlign() {
        return this.isHebrewMode ? 'right' : 'left';
    }

    get subjectInputStyle() {
        return this.isHebrewMode ? 'direction: rtl; text-align: right;' : '';
    }

    get bodyContainerClass() {
        return this.isHebrewMode ? 'rtl-editor' : '';
    }

    get acceptedFormats() {
        return [
            '.pdf',
            '.doc',
            '.docx',
            '.xls',
            '.xlsx',
            '.ppt',
            '.pptx',
            '.txt',
            '.csv',
            '.png',
            '.jpg',
            '.jpeg',
            '.gif',
            '.zip',
            '.mp4',
            '.mov',
            '.avi',
            '.webm',
            '.mkv',
            '.mp3',
            '.wav',
            '.ogg',
            '.m4a'
        ];
    }

    get hasAttachments() {
        return this.attachedFiles && this.attachedFiles.length > 0;
    }

    get enrichedAttachedFiles() {
        const base = window.location.origin;
        return (this.attachedFiles || []).map((f) => ({
            ...f,
            previewUrl: `${base}/lightning/r/ContentDocument/${f.documentId}/view`
        }));
    }

    get sendButtonLabel() {
        return this.isSending ? this.labels.sending : this.labels.send;
    }

    get isSendDisabled() {
        return this.isLoading || this.isSending;
    }

    get showFromDropdown() {
        return !this.useManualFrom;
    }

    get showManualFromInput() {
        return this.useManualFrom;
    }

    get toggleFromLabel() {
        return this.useManualFrom
            ? this.labels.usePresetAddress
            : this.labels.enterCustomAddress;
    }

    get hasFromOptions() {
        return this.fromAddressOptions && this.fromAddressOptions.length > 0;
    }

    // Related Files Picker getters
    get hasRelatedFiles() {
        return this.relatedFiles && this.relatedFiles.length > 0;
    }

    get displayedRelatedFiles() {
        if (!this.relatedFiles) return [];
        const attachedIds = new Set(
            (this.attachedFiles || []).map((f) => f.documentId)
        );
        const hiddenIds = new Set(this.hiddenRelatedFileIds || []);
        const baseRow =
            'display: flex; align-items: center; padding: 0.5rem; border: 1px solid #e5e7eb; border-radius: 4px; margin-bottom: 0.25rem; cursor: pointer;';
        return this.relatedFiles
            .filter((f) => !hiddenIds.has(f.contentDocumentId))
            .map((f) => {
                const isAttached = attachedIds.has(f.contentDocumentId);
                return {
                    ...f,
                    isAttached,
                    actionIconName: isAttached
                        ? 'utility:check'
                        : 'utility:add',
                    actionTitle: isAttached
                        ? 'Attached — click × to remove'
                        : 'Click to attach',
                    rowStyle:
                        baseRow +
                        (isAttached
                            ? ' background: #ecfdf5; border-color: #86efac;'
                            : ' background: white;')
                };
            });
    }

    // Related Contacts Picker getters
    get hasRelatedContacts() {
        return this.relatedContacts && this.relatedContacts.length > 0;
    }

    // Email Templates getters
    get hasTemplates() {
        return this.emailTemplates && this.emailTemplates.length > 0;
    }

    get templateOptions() {
        if (!this.emailTemplates) return [];

        // Group by folder
        const grouped = {};
        this.emailTemplates.forEach((t) => {
            const folder = t.folderName || 'Unfiled';
            if (!grouped[folder]) grouped[folder] = [];
            grouped[folder].push(t);
        });

        // Build options with folder headers
        const selectLabel = this.isHebrewMode
            ? '-- בחר תבנית --'
            : '-- Select Template --';
        const options = [{ label: selectLabel, value: '' }];
        Object.keys(grouped)
            .sort()
            .forEach((folder) => {
                grouped[folder].forEach((t) => {
                    options.push({
                        label: `${folder} > ${t.name}`,
                        value: t.id
                    });
                });
            });

        return options;
    }

    // Load email templates and auto-apply the user's last-used one (if still active).
    async loadTemplates() {
        try {
            this.emailTemplates = await getEmailTemplates();
        } catch (error) {
            console.error('Error loading templates:', error);
            return;
        }

        try {
            const lastTemplateId = await getLastUsedTemplateId();
            if (
                lastTemplateId &&
                this.emailTemplates.some((t) => t.id === lastTemplateId)
            ) {
                this.selectedTemplateId = lastTemplateId;
                await this.applyTemplate(lastTemplateId, {
                    showSuccessToast: false,
                    persist: false
                });
            }
        } catch (error) {
            // Auto-applying the last template is best-effort; failures shouldn't block the composer.
            console.warn('Could not auto-apply last-used template:', error);
        }
    }

    // Handle template selection
    async handleTemplateChange(event) {
        const templateId = event.detail.value;
        this.selectedTemplateId = templateId;

        if (!templateId) return;

        await this.applyTemplate(templateId, {
            showSuccessToast: true,
            persist: true
        });
    }

    async applyTemplate(templateId, options) {
        const opts = options || {};
        this.isLoadingTemplate = true;
        try {
            const result = await mergeEmailTemplate({
                templateId: templateId,
                recordId: this._recordId
            });

            if (result.subject) {
                this.subject = result.subject;
            }
            if (result.htmlBody) {
                this.body = result.htmlBody;
                this._liveBody = undefined; // reset so template value is used until user types
            } else if (result.body) {
                this.body = result.body.replace(/\n/g, '<br/>');
                this._liveBody = undefined;
            }

            if (opts.showSuccessToast) {
                this.showToast(
                    'Success',
                    this.isHebrewMode
                        ? 'התבנית הוחלה בהצלחה'
                        : 'Template applied successfully',
                    'success'
                );
            }

            if (opts.persist) {
                try {
                    await setLastUsedTemplateId({ templateId: templateId });
                } catch (persistError) {
                    // Persistence failure shouldn't surface to the user — the template was applied successfully.
                    console.warn(
                        'Could not save last-used template:',
                        persistError
                    );
                }
            }
        } catch (error) {
            console.error('Error merging template:', error);
            if (opts.showSuccessToast) {
                this.showToast('Error', this.getErrorMessage(error), 'error');
            }
        } finally {
            this.isLoadingTemplate = false;
        }
    }

    handleToggleLanguage() {
        this.isHebrewMode = !this.isHebrewMode;

        // Save preference to localStorage
        try {
            localStorage.setItem(STORAGE_KEY, this.isHebrewMode.toString());
        } catch (e) {
            console.warn('Could not save to localStorage:', e);
        }

        // Apply RTL styling to rich text editor
        this.applyRtlToEditor();
    }

    applyRtlToEditor() {
        // Use setTimeout to ensure DOM is updated
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            const richTextEditor = this.template.querySelector(
                'lightning-input-rich-text'
            );
            if (richTextEditor) {
                const editorContainer =
                    richTextEditor.shadowRoot?.querySelector('.ql-editor') ||
                    richTextEditor.querySelector('.ql-editor');
                if (editorContainer) {
                    editorContainer.style.direction = this.isHebrewMode
                        ? 'rtl'
                        : 'ltr';
                    editorContainer.style.textAlign = this.isHebrewMode
                        ? 'right'
                        : 'left';
                }
            }
        }, 100);
    }

    renderedCallback() {
        // Apply RTL to editor after render if in Hebrew mode
        if (this.isHebrewMode) {
            this.applyRtlToEditor();
        }
    }

    async loadEmailDefaults() {
        try {
            console.log(
                'loadEmailDefaults called with recordId:',
                this._recordId
            );
            const defaults = await getEmailDefaults({
                recordId: this._recordId
            });

            console.log('Email defaults received:', JSON.stringify(defaults));

            if (defaults.toAddress) {
                this.toAddress = defaults.toAddress;
            }

            // Set default subject (FirstName LastName ת.ז NationalID)
            if (defaults.defaultSubject) {
                this.subject = defaults.defaultSubject;
            }

            // Handle from addresses
            if (defaults.fromAddresses && defaults.fromAddresses.length > 0) {
                const options = [];
                for (const addr of defaults.fromAddresses) {
                    this.fromAddressMap.set(
                        addr.address,
                        addr.orgWideEmailAddressId
                    );
                    options.push({ label: addr.label, value: addr.address });
                }
                this.fromAddressOptions = options;

                // Set default selection AFTER options are set
                if (options.length > 0) {
                    this.selectedFromAddress = options[0].value;
                }

                console.log(
                    'From options:',
                    JSON.stringify(this.fromAddressOptions)
                );
                console.log('Selected from:', this.selectedFromAddress);
            } else {
                // No preset options - default to manual entry
                console.warn(
                    'No from addresses returned, defaulting to manual entry'
                );
                this.useManualFrom = true;
            }
        } catch (error) {
            console.error('Error loading email defaults:', error);
            this.showToast('Error', this.getErrorMessage(error), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    // Load related files and contacts for the pickers
    async loadRelatedFilesAndContacts() {
        if (!this._recordId) {
            this.relatedFiles = [];
            this.relatedContacts = [];
            return;
        }

        // Load files
        try {
            this.relatedFiles = await getRelatedFiles({
                recordId: this._recordId
            });
        } catch (error) {
            console.error('Error loading related files:', error);
            this.relatedFiles = [];
        }

        // Load contacts
        try {
            this.relatedContacts = await getRelatedContacts({
                recordId: this._recordId
            });
        } catch (error) {
            console.error('Error loading related contacts:', error);
            this.relatedContacts = [];
        }
    }

    // Toggle Related Files Picker
    handleToggleFilesPicker() {
        this.showFilesPicker = !this.showFilesPicker;
        if (this.showFilesPicker) {
            this.showContactsPicker = false;
            this.showToContactSearch = false;
            this.showCcContactSearch = false;
            this.showExternalFilesPicker = false;
        }
    }

    // Toggle Related Contacts Picker
    handleToggleContactsPicker() {
        this.showContactsPicker = !this.showContactsPicker;
        if (this.showContactsPicker) {
            this.showFilesPicker = false;
            this.showToContactSearch = false;
            this.showCcContactSearch = false;
            this.showExternalFilesPicker = false;
        }
    }

    // ============ External Record Files Picker ============

    handleToggleExternalFilesPicker() {
        this.showExternalFilesPicker = !this.showExternalFilesPicker;
        if (this.showExternalFilesPicker) {
            this.showFilesPicker = false;
            this.showContactsPicker = false;
            this.showToContactSearch = false;
            this.showCcContactSearch = false;
        }
    }

    handleExternalObjectTypeChange(event) {
        this.externalObjectType = event.detail.value;
        this.externalSearchResults = [];
        this.selectedExternalRecord = null;
        this.externalRecordFiles = [];
        if (this.externalSearchTerm && this.externalSearchTerm.length >= 2) {
            this.performExternalRecordSearch();
        }
    }

    handleExternalSearchChange(event) {
        this.externalSearchTerm = event.detail.value;

        if (this.externalSearchTimeout) {
            clearTimeout(this.externalSearchTimeout);
        }

        if (this.externalSearchTerm && this.externalSearchTerm.length >= 2) {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            this.externalSearchTimeout = setTimeout(() => {
                this.performExternalRecordSearch();
            }, 300);
        } else {
            this.externalSearchResults = [];
        }
    }

    async performExternalRecordSearch() {
        if (
            !this.externalSearchTerm ||
            this.externalSearchTerm.length < 2 ||
            !this.externalObjectType
        ) {
            return;
        }

        this.isSearchingExternalRecords = true;

        try {
            const results = await searchRecordsForLinking({
                searchTerm: this.externalSearchTerm,
                objectType: this.externalObjectType
            });
            this.externalSearchResults = results || [];
        } catch (error) {
            console.error('External record search error:', error);
            this.externalSearchResults = [];
            this.showToast('Error', this.getErrorMessage(error), 'error');
        } finally {
            this.isSearchingExternalRecords = false;
        }
    }

    async handleSelectExternalRecord(event) {
        const recordId = event.currentTarget.dataset.id;
        const record = this.externalSearchResults.find(
            (r) => r.recordId === recordId
        );
        if (!record) return;

        this.selectedExternalRecord = record;
        this.externalRecordFiles = [];
        this.isLoadingExternalFiles = true;

        try {
            const files = await getRelatedFiles({ recordId });
            this.externalRecordFiles = files || [];
        } catch (error) {
            console.error('Error loading external record files:', error);
            this.externalRecordFiles = [];
            this.showToast('Error', this.getErrorMessage(error), 'error');
        } finally {
            this.isLoadingExternalFiles = false;
        }
    }

    handleClearExternalRecord() {
        this.selectedExternalRecord = null;
        this.externalRecordFiles = [];
    }

    handleSelectExternalFile(event) {
        const contentDocumentId = event.currentTarget.dataset.id;
        const file = this.externalRecordFiles.find(
            (f) => f.contentDocumentId === contentDocumentId
        );
        if (!file) return;

        const alreadyAttached = this.attachedFiles.some(
            (f) => f.documentId === contentDocumentId
        );
        if (alreadyAttached) {
            this.showToast('Info', 'This file is already attached', 'info');
            return;
        }

        if (file.contentSize && file.contentSize > MAX_FILE_SIZE) {
            const sizeMB = (file.contentSize / 1048576).toFixed(1);
            const msg = this.isHebrewMode
                ? `הקובץ "${file.fullName}" (${sizeMB} MB) חורג ממגבלת 25MB ולא ניתן לצרפו.`
                : `File "${file.fullName}" (${sizeMB} MB) exceeds the 25MB limit and cannot be attached.`;
            this.showToast(
                this.isHebrewMode ? 'אזהרה' : 'Warning',
                msg,
                'warning'
            );
            return;
        }

        this.attachedFiles = [
            ...this.attachedFiles,
            {
                documentId: file.contentDocumentId,
                name: file.fullName
            }
        ];
        this.showToast(
            'Success',
            `File "${file.fullName}" attached`,
            'success'
        );
    }

    // ============ Global Contact Search ============

    get hasContactSearchResults() {
        return (
            this.contactSearchResults && this.contactSearchResults.length > 0
        );
    }

    handleToggleToContactSearch() {
        this.showToContactSearch = !this.showToContactSearch;
        if (this.showToContactSearch) {
            this.showCcContactSearch = false;
            this.showFilesPicker = false;
            this.showContactsPicker = false;
            this.showExternalFilesPicker = false;
            this.contactSearchTerm = '';
            this.contactSearchResults = [];
        }
    }

    handleToggleCcContactSearch() {
        this.showCcContactSearch = !this.showCcContactSearch;
        if (this.showCcContactSearch) {
            this.showToContactSearch = false;
            this.showFilesPicker = false;
            this.showContactsPicker = false;
            this.showExternalFilesPicker = false;
            this.contactSearchTerm = '';
            this.contactSearchResults = [];
        }
    }

    handleContactSearchChange(event) {
        this.contactSearchTerm = event.detail.value;

        if (this.contactSearchTimeout) {
            clearTimeout(this.contactSearchTimeout);
        }

        if (this.contactSearchTerm && this.contactSearchTerm.length >= 2) {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            this.contactSearchTimeout = setTimeout(() => {
                this.performContactSearch();
            }, 300);
        } else {
            this.contactSearchResults = [];
        }
    }

    async performContactSearch() {
        if (!this.contactSearchTerm || this.contactSearchTerm.length < 2) {
            return;
        }

        this.isSearchingContacts = true;

        try {
            const results = await searchAllContacts({
                searchTerm: this.contactSearchTerm
            });

            this.contactSearchResults = results.map((c) => {
                const details = [c.accountName, c.title]
                    .filter(Boolean)
                    .join(' · ');
                return {
                    ...c,
                    displayLabel: `${c.name} (${c.email})`,
                    accountInfo: details ? ` - ${details}` : ''
                };
            });
        } catch (error) {
            console.error('Contact search error:', error);
            this.contactSearchResults = [];
        } finally {
            this.isSearchingContacts = false;
        }
    }

    handleSelectContactForTo(event) {
        const contactId = event.currentTarget.dataset.id;
        const contact = this.contactSearchResults.find(
            (c) => c.contactId === contactId
        );

        if (contact && contact.email) {
            let currentTo = this.toAddress || '';
            if (currentTo.trim() !== '') {
                if (
                    !currentTo
                        .toLowerCase()
                        .includes(contact.email.toLowerCase())
                ) {
                    currentTo += ', ' + contact.email;
                } else {
                    this.showToast(
                        this.isHebrewMode ? 'מידע' : 'Info',
                        this.isHebrewMode
                            ? 'כתובת זו כבר קיימת'
                            : 'This address is already added',
                        'info'
                    );
                    return;
                }
            } else {
                currentTo = contact.email;
            }
            this.toAddress = currentTo;
            this.showToast(
                this.isHebrewMode ? 'הצלחה' : 'Success',
                this.isHebrewMode
                    ? `${contact.name} נוסף`
                    : `${contact.name} added`,
                'success'
            );
        }
    }

    handleSelectContactForCc(event) {
        const contactId = event.currentTarget.dataset.id;
        const contact = this.contactSearchResults.find(
            (c) => c.contactId === contactId
        );

        if (contact && contact.email) {
            let currentCc = this.ccAddress || '';
            if (currentCc.trim() !== '') {
                if (
                    !currentCc
                        .toLowerCase()
                        .includes(contact.email.toLowerCase())
                ) {
                    currentCc += ', ' + contact.email;
                } else {
                    this.showToast(
                        this.isHebrewMode ? 'מידע' : 'Info',
                        this.isHebrewMode
                            ? 'כתובת זו כבר קיימת בהעתק'
                            : 'This address is already in CC',
                        'info'
                    );
                    return;
                }
            } else {
                currentCc = contact.email;
            }
            this.ccAddress = currentCc;
            this.showToast(
                this.isHebrewMode ? 'הצלחה' : 'Success',
                this.isHebrewMode
                    ? `${contact.name} נוסף להעתק`
                    : `${contact.name} added to CC`,
                'success'
            );
        }
    }

    // Click on a row => attach (no-op if already attached); detach uses the explicit × button.
    handleSelectRelatedFile(event) {
        const contentDocumentId = event.currentTarget.dataset.id;
        const file = this.relatedFiles.find(
            (f) => f.contentDocumentId === contentDocumentId
        );
        if (!file) return;

        const alreadyAttached = this.attachedFiles.some(
            (f) => f.documentId === contentDocumentId
        );
        if (alreadyAttached) {
            this.showToast('Info', 'This file is already attached', 'info');
            return;
        }

        if (file.contentSize && file.contentSize > MAX_FILE_SIZE) {
            const sizeMB = (file.contentSize / 1048576).toFixed(1);
            const msg = this.isHebrewMode
                ? `הקובץ "${file.fullName}" (${sizeMB} MB) חורג ממגבלת 25MB ולא ניתן לצרפו.`
                : `File "${file.fullName}" (${sizeMB} MB) exceeds the 25MB limit and cannot be attached.`;
            this.showToast(
                this.isHebrewMode ? 'אזהרה' : 'Warning',
                msg,
                'warning'
            );
            return;
        }

        this.attachedFiles = [
            ...this.attachedFiles,
            {
                documentId: file.contentDocumentId,
                name: file.fullName
            }
        ];
        this.showToast(
            'Success',
            `File "${file.fullName}" attached`,
            'success'
        );
    }

    // Hide a file from the picker view (local only — does not affect the record).
    // Also detaches the file if it was attached.
    handleHideRelatedFile(event) {
        event.stopPropagation();
        const contentDocumentId = event.currentTarget.dataset.id;
        if (!contentDocumentId) return;

        if (!this.hiddenRelatedFileIds.includes(contentDocumentId)) {
            this.hiddenRelatedFileIds = [
                ...this.hiddenRelatedFileIds,
                contentDocumentId
            ];
        }

        const wasAttached = this.attachedFiles.some(
            (f) => f.documentId === contentDocumentId
        );
        if (wasAttached) {
            this.attachedFiles = this.attachedFiles.filter(
                (f) => f.documentId !== contentDocumentId
            );
        }
    }

    // Select a related contact to add to CC
    handleSelectContact(event) {
        const contactId = event.currentTarget.dataset.id;
        const contact = this.relatedContacts.find(
            (c) => c.contactId === contactId
        );

        if (contact && contact.email) {
            // Add to CC field
            let currentCc = this.ccAddress || '';
            if (currentCc.trim() !== '') {
                // Check if email already exists in CC
                if (
                    !currentCc
                        .toLowerCase()
                        .includes(contact.email.toLowerCase())
                ) {
                    currentCc += ', ' + contact.email;
                } else {
                    this.showToast(
                        'Info',
                        'This address is already in CC',
                        'info'
                    );
                    return;
                }
            } else {
                currentCc = contact.email;
            }
            this.ccAddress = currentCc;
            this.showToast('Success', `${contact.name} added to CC`, 'success');
        }
    }

    handleToggleFromMode() {
        this.useManualFrom = !this.useManualFrom;
        // Clear the other field when toggling
        if (this.useManualFrom) {
            this.manualFromAddress = '';
        } else if (this.fromAddressOptions.length > 0) {
            this.selectedFromAddress = this.fromAddressOptions[0].value;
        }
    }

    handleFromChange(event) {
        this.selectedFromAddress = event.detail.value;
    }
    handleManualFromChange(event) {
        this.manualFromAddress = event.detail.value;
    }
    handleToChange(event) {
        this.toAddress = event.detail.value;
    }
    handleCcChange(event) {
        this.ccAddress = event.detail.value;
    }
    handleBccChange(event) {
        this.bccAddress = event.detail.value;
    }
    handleSubjectChange(event) {
        this.subject = event.target.value;
    }
    handleBodyChange(event) {
        // Store in a non-reactive variable to avoid re-rendering the editor on each
        // keystroke. Re-rendering via this.body strips complex HTML (signatures, images)
        // that the rich-text editor serialises differently than what was set programmatically.
        // The editor manages its own content; we read from it directly when sending.
        this._liveBody = event.target.value;
    }

    async handleUploadFinished(event) {
        const uploadedFiles = event.detail.files;

        if (!uploadedFiles || uploadedFiles.length === 0) return;

        try {
            const docIds = uploadedFiles.map((f) => f.documentId);
            const sizeResults = await getFileSizes({
                contentDocumentIds: docIds
            });

            const sizeMap = new Map();
            sizeResults.forEach((info) => {
                sizeMap.set(info.contentDocumentId, info);
            });

            const validFiles = [];
            const rejectedFiles = [];

            uploadedFiles.forEach((file) => {
                const sizeInfo = sizeMap.get(file.documentId);
                if (sizeInfo && sizeInfo.fileSize > MAX_FILE_SIZE) {
                    rejectedFiles.push(sizeInfo);
                } else {
                    validFiles.push({
                        documentId: file.documentId,
                        name: file.name
                    });
                }
            });

            if (validFiles.length > 0) {
                this.attachedFiles = [...this.attachedFiles, ...validFiles];
            }

            if (rejectedFiles.length > 0) {
                const names = rejectedFiles
                    .map((f) => `"${f.fileName}" (${f.formattedSize})`)
                    .join(', ');
                const msg = this.isHebrewMode
                    ? `הקבצים הבאים חורגים ממגבלת 25MB ולא צורפו: ${names}`
                    : `The following files exceed the 25MB limit and were not attached: ${names}`;
                this.showToast(
                    this.isHebrewMode ? 'אזהרה' : 'Warning',
                    msg,
                    'warning'
                );
            }

            if (validFiles.length > 0) {
                const successMsg = this.isHebrewMode
                    ? `${validFiles.length} קובץ/ים צורפו בהצלחה.`
                    : `${validFiles.length} file(s) attached successfully.`;
                this.showToast(
                    this.isHebrewMode ? 'קבצים צורפו' : 'Files Attached',
                    successMsg,
                    'success'
                );
            }
        } catch (error) {
            console.error('Error validating file sizes:', error);
            // Fallback: attach all files without size validation
            const newFiles = uploadedFiles.map((file) => ({
                documentId: file.documentId,
                name: file.name
            }));
            this.attachedFiles = [...this.attachedFiles, ...newFiles];
            this.showToast(
                this.isHebrewMode ? 'קבצים צורפו' : 'Files Attached',
                this.isHebrewMode
                    ? `${uploadedFiles.length} קובץ/ים צורפו (לא ניתן היה לאמת גודל).`
                    : `${uploadedFiles.length} file(s) attached (size validation unavailable).`,
                'success'
            );
        }
    }

    handleRemoveFile(event) {
        const documentId = event.currentTarget.dataset.id;
        this.attachedFiles = this.attachedFiles.filter(
            (file) => file.documentId !== documentId
        );
    }

    handleCancel() {
        this.closeModal();
    }

    async handleSend() {
        if (!this.validateForm()) return;
        this.isSending = true;
        try {
            // Determine which from address to use
            let orgWideEmailAddressId = null;
            if (!this.useManualFrom) {
                orgWideEmailAddressId = this.fromAddressMap.get(
                    this.selectedFromAddress
                );
            }

            // Use _liveBody (from user edits) if available, otherwise fall back to
            // this.body (the last programmatically set template value).
            let finalBody =
                this._liveBody !== undefined ? this._liveBody : this.body;
            if (this.isHebrewMode && finalBody) {
                finalBody = `<div dir="rtl" style="direction: rtl; text-align: right;">${finalBody}</div>`;
            }

            const contentDocumentIds = this.attachedFiles.map(
                (file) => file.documentId
            );
            const sentId = await sendEmail({
                recordId: this.recordId,
                toAddress: this.toAddress,
                ccAddress: this.ccAddress || null,
                bccAddress: this.bccAddress || null,
                subject: this.subject,
                body: finalBody,
                isHtml: true,
                orgWideEmailAddressId: orgWideEmailAddressId || null,
                contentDocumentIds:
                    contentDocumentIds.length > 0 ? contentDocumentIds : null,
                inReplyToId: null
            });
            if (!sentId) {
                // Apex returns null when the platform send actually failed
                // (e.g. the sender domain isn't verified). The reason is in the
                // messaging log — don't show a false success toast.
                this.showToast(
                    this.isHebrewMode ? 'שגיאה' : 'Error',
                    this.isHebrewMode
                        ? 'המייל לא נשלח. הניסיון תועד — בדקו את יומן ההודעות לסיבה.'
                        : 'Email was not sent. The attempt was logged — check the messaging log for the reason.',
                    'error'
                );
                return;
            }
            this.showToast('Success', 'Email sent successfully.', 'success');
            await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            this.closeModal();
        } catch (error) {
            console.error('Error sending email:', error);
            this.showToast('Error', this.getErrorMessage(error), 'error');
        } finally {
            this.isSending = false;
        }
    }

    validateForm() {
        const allValid = [
            ...this.template.querySelectorAll(
                'lightning-input, lightning-combobox'
            )
        ].reduce((validSoFar, inputField) => {
            inputField.reportValidity();
            return validSoFar && inputField.checkValidity();
        }, true);
        if (!allValid) return false;

        // Validate from address
        if (this.useManualFrom) {
            if (
                !this.manualFromAddress ||
                this.manualFromAddress.trim() === ''
            ) {
                this.showToast(
                    'Error',
                    'Please enter a from email address.',
                    'error'
                );
                return false;
            }
        } else {
            if (
                !this.selectedFromAddress ||
                this.selectedFromAddress.trim() === ''
            ) {
                this.showToast(
                    'Error',
                    'Please select a from email address.',
                    'error'
                );
                return false;
            }
        }

        if (!this.toAddress || this.toAddress.trim() === '') {
            this.showToast(
                'Error',
                'Please enter a recipient email address.',
                'error'
            );
            return false;
        }
        if (!this.subject || this.subject.trim() === '') {
            this.showToast('Error', 'Please enter a subject.', 'error');
            return false;
        }
        return true;
    }

    closeModal() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    getErrorMessage(error) {
        if (error?.body?.message) return error.body.message;
        if (error?.message) return error.message;
        if (typeof error === 'string') return error;
        return 'An unexpected error occurred.';
    }
}