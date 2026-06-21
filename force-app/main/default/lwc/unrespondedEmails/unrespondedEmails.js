import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import USER_ID from '@salesforce/user/Id';
import USER_NAME_FIELD from '@salesforce/schema/User.Name';
import EMAIL_ACCOUNT_FIELD from '@salesforce/schema/Email_Correspondence__c.Account__c';
import EMAIL_CONTACT_FIELD from '@salesforce/schema/Email_Correspondence__c.Contact__c';

import getUnrespondedEmails from '@salesforce/apex/SendEmailController.getUnrespondedEmails';
import getAvailableFromAddresses from '@salesforce/apex/SendEmailController.getAvailableFromAddresses';
import sendEmail from '@salesforce/apex/SendEmailController.sendEmail';
import linkEmailToRecord from '@salesforce/apex/SendEmailController.linkEmailToRecord';
import linkEmailToRecordWithNotes from '@salesforce/apex/SendEmailController.linkEmailToRecordWithNotes';
import linkEmailToMultipleOffers from '@salesforce/apex/SendEmailController.linkEmailToMultipleOffers';
import unlinkEmailFromRecord from '@salesforce/apex/SendEmailController.unlinkEmailFromRecord';
import searchRecordsForLinking from '@salesforce/apex/SendEmailController.searchRecordsForLinking';
import createTaskFromEmail from '@salesforce/apex/SendEmailController.createTaskFromEmail';
import getUsers from '@salesforce/apex/SendEmailController.getUsers';
import dismissEmail from '@salesforce/apex/SendEmailController.dismissEmail';
import toggleEmailFlag from '@salesforce/apex/SendEmailController.toggleEmailFlag';
import saveEmailNote from '@salesforce/apex/SendEmailController.saveEmailNote';
import getEmailLinkedRecords from '@salesforce/apex/SendEmailController.getEmailLinkedRecords';
import getRelatedFiles from '@salesforce/apex/SendEmailController.getRelatedFiles';
import getRelatedContacts from '@salesforce/apex/SendEmailController.getRelatedContacts';
import searchAllContacts from '@salesforce/apex/SendEmailController.searchAllContacts';
import getFilesByIds from '@salesforce/apex/SendEmailController.getFilesByIds';
import getEmailTemplates from '@salesforce/apex/SendEmailController.getEmailTemplates';
import mergeEmailTemplate from '@salesforce/apex/SendEmailController.mergeEmailTemplate';
import getLastUsedTemplateId from '@salesforce/apex/SendEmailController.getLastUsedTemplateId';
import setLastUsedTemplateId from '@salesforce/apex/SendEmailController.setLastUsedTemplateId';
import getFileSizes from '@salesforce/apex/SendEmailController.getFileSizes';
import linkFilesToRecord from '@salesforce/apex/SendEmailController.linkFilesToRecord';
import getRecordTypesForObject from '@salesforce/apex/SendEmailController.getRecordTypesForObject';
import markEmailOpened from '@salesforce/apex/SendEmailController.markEmailOpened';
import uploadBase64File from '@salesforce/apex/SendEmailController.uploadBase64File';
import getBase64ForVersionIds from '@salesforce/apex/SendEmailController.getBase64ForVersionIds';

// Character limit for email body (Salesforce Long Text Area)
const BODY_CHAR_LIMIT = 131072;
const MAX_FILE_SIZE = 25000000; // 25 MB in bytes

export default class UnrespondedEmails extends NavigationMixin(
    LightningElement
) {
    @api fromAddressFilter = '';
    @api componentTitle = '';

    @track emails = [];
    @track isLoading = true;
    @track expandedEmailId = null;
    @track isCollapsed = false;

    currentUserName = '';
    @wire(getRecord, { recordId: USER_ID, fields: [USER_NAME_FIELD] })
    wiredCurrentUser({ data }) {
        if (data) {
            this.currentUserName = getFieldValue(data, USER_NAME_FIELD) || '';
        }
    }
    @track selectedEmailFiles = [];
    @track isLoadingSelectedFiles = false;

    @track timeFilter = 'all';
    @track objectFilter = 'all';
    @track directionFilter = 'inbound';
    @track searchTerm = '';

    @track showEmailModal = false;
    @track modalMode = 'reply'; // 'reply', 'replyAll', 'forward'
    @track modalToAddress = '';
    @track modalCcAddress = '';
    @track modalSubject = '';
    @track modalBody = '';
    @track modalQuotedText = '';
    @track modalFromAddress = '';
    @track modalRecordId = null;
    @track fromAddressOptions = [];
    @track attachedFiles = [];
    @track isSending = false;
    @track isDragOver = false;
    @track isUploadingDrop = false;
    // Note editor modal (pencil icon next to each row)
    @track noteEditorOpen = false;
    @track noteEditorEmailId = null;
    @track noteDraft = '';
    @track noteSaving = false;

    // Link to Record modal
    @track showLinkModal = false;
    @track linkObjectType = '';
    @track linkSearchTerm = '';
    @track linkSearchResults = [];
    @track selectedLinkRecord = null;
    // Multi-select state for Offer (Life_Application) linking: lets the
    // user pick several offers in one trip. Stays empty for other
    // object types — single-select behavior preserved.
    @track selectedOfferIds = [];
    @track isLinking = false;
    @track isSearching = false;
    @track existingLinks = [];
    @track isLoadingLinks = false;
    @track linkNotesText = '';
    linkEmailId = null;

    // Inline create-new-record state
    @track showInlineCreate = false;
    @track inlineRecordTypeOptions = [];
    @track inlineRecordTypeId = '';
    @track isLoadingRecordTypes = false;
    @track isCreatingNewRecord = false;
    @track showAllInlineFields = false;

    @wire(getRecord, {
        recordId: '$linkEmailId',
        fields: [EMAIL_ACCOUNT_FIELD, EMAIL_CONTACT_FIELD]
    })
    wiredEmailRecord;

    get emailDefaultAccountId() {
        return getFieldValue(
            this.wiredEmailRecord && this.wiredEmailRecord.data,
            EMAIL_ACCOUNT_FIELD
        );
    }

    get emailDefaultContactId() {
        return getFieldValue(
            this.wiredEmailRecord && this.wiredEmailRecord.data,
            EMAIL_CONTACT_FIELD
        );
    }

    // Create Task modal
    @track showTaskModal = false;
    @track taskAssignedTo = '';
    @track userOptions = [];
    @track isCreatingTask = false;
    @track isLoadingUsers = false;
    taskEmailId = null;

    // Dismiss state
    @track isDismissing = false;

    // File-to-record linking
    @track selectedFileIds = [];
    @track showFileLinkModal = false;
    @track fileLinkObjectType = '';
    @track fileLinkSearchTerm = '';
    @track fileLinkSearchResults = [];
    @track selectedFileLinkRecord = null;
    @track isSearchingFileLink = false;
    @track isLinkingFiles = false;
    fileLinkSearchTimeout = null;
    // Document IDs the modal will link (selection or single chip)
    fileLinkDocumentIds = [];

    // Related Files Picker
    @track relatedFiles = [];
    @track showFilesPicker = false;
    @track isLoadingFiles = false;
    // ContentDocumentIds the user dismissed from the picker view (local-only hide; record is untouched)
    @track hiddenRelatedFileIds = [];

    // Related Contacts Picker (for record-related contacts)
    @track relatedContacts = [];
    @track showContactsPicker = false;
    @track isLoadingContacts = false;

    // Global Contact Search (Option C - for To/CC fields)
    @track showToContactSearch = false;
    @track showCcContactSearch = false;
    @track contactSearchTerm = '';
    @track contactSearchResults = [];
    @track isSearchingContacts = false;

    // Email Templates
    @track emailTemplates = [];
    @track selectedTemplateId = '';
    @track showTemplatePicker = false;
    @track isLoadingTemplates = false;
    @track isMergingTemplate = false;

    // Template Record Picker (for merge fields when no record context)
    @track showTemplateRecordPicker = false;
    @track templateMergeObjectType = '';
    @track templateMergeSearchTerm = '';
    @track templateMergeSearchResults = [];
    @track selectedTemplateRecord = null;
    @track isSearchingTemplateRecords = false;
    @track pendingTemplateId = null; // Store template ID while user selects record

    // Files-source Record Picker (new-email mode: pick a record to browse its files)
    @track showFilesSourcePicker = false;
    @track filesSourceObjectType = '';
    @track filesSourceSearchTerm = '';
    @track filesSourceSearchResults = [];
    @track selectedFilesSourceRecord = null;
    @track isSearchingFilesSource = false;

    @track modalBccAddress = '';

    fromAddressMap = new Map();
    emailLinkedRecordsMap = new Map();
    selectedEmail = null;
    contactSearchTimeout = null;

    connectedCallback() {
        this.loadEmails();
    }

    async loadEmails() {
        this.isLoading = true;
        try {
            const data = await getUnrespondedEmails({
                timeFilter: this.timeFilter,
                objectFilter: this.objectFilter,
                fromAddressFilter: this.fromAddressFilter,
                directionFilter: this.directionFilter
            });
            await this.fetchLinkedRecordsForEmails(data);
            this.emails = data.map((email) => this.processEmail(email));
        } catch (error) {
            console.error('Error loading emails:', error);
            this.showToast('שגיאה', 'טעינת האימיילים נכשלה', 'error');
        } finally {
            this.isLoading = false;
        }
    }

    async fetchLinkedRecordsForEmails(emails) {
        this.emailLinkedRecordsMap.clear();
        const promises = emails.map(async (email) => {
            try {
                const links = await getEmailLinkedRecords({
                    emailCorrespondenceId: email.id
                });
                this.emailLinkedRecordsMap.set(email.id, links);
            } catch (error) {
                console.error(
                    'Error fetching links for email:',
                    email.id,
                    error
                );
                this.emailLinkedRecordsMap.set(email.id, []);
            }
        });
        await Promise.all(promises);
    }

    get displayTitle() {
        if (this.componentTitle) return this.componentTitle;
        if (this.directionFilter === 'inbound') return 'אימיילים נכנסים';
        if (this.directionFilter === 'outbound') return 'אימיילים יוצאים';
        if (this.directionFilter === 'urgent') return 'אימיילים דחופים';
        if (this.directionFilter === 'read') return 'אימיילים שנקראו';
        if (this.directionFilter === 'unread') return 'אימיילים שלא נקראו';
        return 'אימיילים';
    }

    get emptyStateText() {
        if (this.directionFilter === 'inbound') {
            return 'אין אימיילים נכנסים כרגע.';
        }
        if (this.directionFilter === 'outbound') {
            return 'אין אימיילים יוצאים כרגע.';
        }
        if (this.directionFilter === 'urgent') {
            return 'אין אימיילים דחופים כרגע.';
        }
        if (this.directionFilter === 'read') {
            return 'אין אימיילים שנקראו כרגע.';
        }
        if (this.directionFilter === 'unread') {
            return 'אין אימיילים שלא נקראו כרגע.';
        }
        return 'אין אימיילים כרגע.';
    }

    get collapseIcon() {
        return this.isCollapsed
            ? 'utility:chevronright'
            : 'utility:chevrondown';
    }

    get collapseTitle() {
        return this.isCollapsed ? 'הרחב' : 'כווץ';
    }

    handleToggleCollapse() {
        this.isCollapsed = !this.isCollapsed;
    }

    handleStopPropagation(event) {
        event.stopPropagation();
    }

    get timeFilterOptions() {
        return [
            { label: 'כל הזמנים', value: 'all' },
            { label: '30 ימים אחרונים', value: '30days' },
            { label: '7 ימים אחרונים', value: '7days' },
            { label: 'היום', value: 'today' }
        ];
    }

    handleSearchChange(event) {
        this.searchTerm = (event.target && event.target.value) || '';
    }

    get filteredEmails() {
        const q = (this.searchTerm || '').trim().toLowerCase();
        if (!q) return this.emails;
        return (this.emails || []).filter((email) => {
            const fields = [
                email.subject,
                email.body,
                email.fromName,
                email.fromAddress,
                email.toAddress,
                email.ccAddress,
                email.note,
                email.displayName
            ];
            return fields.some((v) => v && String(v).toLowerCase().includes(q));
        });
    }

    get directionFilterOptions() {
        return [
            { label: 'הכל', value: 'all' },
            { label: 'נכנסים', value: 'inbound' },
            { label: 'יוצאים', value: 'outbound' },
            { label: 'נקראו', value: 'read' },
            { label: 'לא נקראו', value: 'unread' },
            { label: 'דחופים', value: 'urgent' }
        ];
    }

    get objectFilterOptions() {
        return [
            { label: 'כל האובייקטים', value: 'all' },
            { label: 'חשבון', value: 'Account' },
            { label: 'איש קשר', value: 'Contact' },
            { label: 'ייעוץ פיננסי', value: 'Finance_Consult' },
            { label: 'בקשת שירות', value: 'Policy_Operation' },
            { label: 'הצעת מחיר', value: 'Offer' },
            { label: 'תביעה', value: 'Claim' },
            { label: 'הצעה', value: 'Life_Application' }
        ];
    }

    get hasEmails() {
        return this.emails && this.emails.length > 0;
    }

    get emailCount() {
        return this.emails ? this.emails.length : 0;
    }

    get modalTitle() {
        if (this.modalMode === 'reply') return '↩️ השב';
        if (this.modalMode === 'replyAll') return '↩️ השב לכולם';
        if (this.modalMode === 'new') return '✉️ הודעה חדשה';
        return '↪️ העבר אימייל';
    }

    get isReplyMode() {
        return this.modalMode === 'reply' || this.modalMode === 'replyAll';
    }

    get isForwardMode() {
        return this.modalMode === 'forward';
    }

    get hasQuotedText() {
        return this.isReplyMode && this.modalQuotedText;
    }

    get hasAttachments() {
        return this.attachedFiles && this.attachedFiles.length > 0;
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

    get sendButtonLabel() {
        if (this.isSending) return 'בשליחה...';
        if (this.modalMode === 'forward') return 'העבר';
        return 'שלח תשובה';
    }

    get linkObjectTypeOptions() {
        return [
            { label: 'בחר סוג אובייקט...', value: '' },
            { label: 'הצעה', value: 'ProFin__Life_Application__c' },
            { label: 'תביעה', value: 'ProFin__Claim__c' },
            { label: 'בקשת שירות', value: 'ProFin__Policy_Operation__c' },
            { label: 'איש קשר', value: 'Contact' },
            { label: 'הזדמנות מכירה', value: 'Opportunity' }
        ];
    }

    get disabledLinkObjectType() {
        return !this.linkObjectType;
    }

    get canCreateNew() {
        return !!this.linkObjectType;
    }

    get createNewLabel() {
        const map = {
            ProFin__Life_Application__c: 'צור הצעה חדשה',
            ProFin__Claim__c: 'צור תביעה חדשה',
            ProFin__Policy_Operation__c: 'צור בקשת שירות חדשה',
            Contact: 'צור איש קשר חדש'
        };
        return map[this.linkObjectType] || 'צור רשומה חדשה';
    }

    get isLifeApplicationCreate() {
        return this.linkObjectType === 'ProFin__Life_Application__c';
    }

    get isContactCreate() {
        return this.linkObjectType === 'Contact';
    }

    get inlineCreateTitle() {
        if (this.isLifeApplicationCreate) return '✨ יצירת הצעה חדשה';
        if (this.isContactCreate) return '✨ יצירת איש קשר חדש';
        return '✨ יצירת רשומה חדשה';
    }

    get inlineRecordTypeLabel() {
        if (this.isLifeApplicationCreate) return 'סוג הצעה';
        if (this.isContactCreate) return 'סוג איש קשר';
        return 'סוג רשומה';
    }

    async handleCreateNewLinkRecord() {
        if (!this.linkObjectType) return;

        const supportsInline =
            this.isLifeApplicationCreate || this.isContactCreate;

        // For unsupported types, fall back to standard navigation.
        if (!supportsInline) {
            this[NavigationMixin.Navigate]({
                type: 'standard__objectPage',
                attributes: {
                    objectApiName: this.linkObjectType,
                    actionName: 'new'
                }
            });
            return;
        }

        this.isLoadingRecordTypes = true;
        this.showInlineCreate = true;
        this.inlineRecordTypeId = '';
        this.showAllInlineFields = false;

        try {
            const types = await getRecordTypesForObject({
                objectApiName: this.linkObjectType
            });
            this.inlineRecordTypeOptions = types || [];
        } catch (error) {
            console.error('Error loading record types:', error);
            this.showToast('שגיאה', 'טעינת סוגי הרשומות נכשלה', 'error');
            this.showInlineCreate = false;
        } finally {
            this.isLoadingRecordTypes = false;
        }
    }

    handleInlineRecordTypeChange(event) {
        this.inlineRecordTypeId = event.detail.value;
    }

    handleCancelInlineCreate() {
        this.showInlineCreate = false;
        this.inlineRecordTypeId = '';
        this.showAllInlineFields = false;
    }

    toggleInlineFields() {
        this.showAllInlineFields = !this.showAllInlineFields;
    }

    get inlineToggleLabel() {
        return this.showAllInlineFields ? 'הסתר שדות נוספים' : 'הצג כל השדות';
    }

    get additionalFieldsClass() {
        return this.showAllInlineFields ? '' : 'slds-hide';
    }

    handleInlineFormSubmit(event) {
        event.preventDefault();
        const fields = event.detail.fields;
        if (this.isLifeApplicationCreate) {
            if (!fields.ProFin__Account__c && this.emailDefaultAccountId) {
                fields.ProFin__Account__c = this.emailDefaultAccountId;
            }
            if (
                !fields.ProFin__Insured_Person__c &&
                this.emailDefaultContactId
            ) {
                fields.ProFin__Insured_Person__c = this.emailDefaultContactId;
            }
        } else if (this.isContactCreate) {
            if (!fields.AccountId && this.emailDefaultAccountId) {
                fields.AccountId = this.emailDefaultAccountId;
            }
        }
        this.isCreatingNewRecord = true;
        const form = this.template.querySelector(
            'lightning-record-edit-form.inline-create-form'
        );
        if (form) {
            form.submit(fields);
        }
    }

    async handleInlineFormSuccess(event) {
        const newRecordId = event.detail && event.detail.id;
        try {
            if (newRecordId) {
                await linkEmailToRecord({
                    emailCorrespondenceId: this.linkEmailId,
                    targetRecordId: newRecordId,
                    objectType: this.linkObjectType
                });
            }
            this.showToast('הצלחה', 'הרשומה נוצרה וקושרה למייל', 'success');
            this.showInlineCreate = false;
            this.inlineRecordTypeId = '';
            this.showAllInlineFields = false;
            await this.loadExistingLinks(this.linkEmailId);
            this.loadEmails();
        } catch (error) {
            console.error('Link after create error:', error);
            this.showToast('שגיאה', this.getErrorMessage(error), 'error');
        } finally {
            this.isCreatingNewRecord = false;
        }
    }

    handleInlineFormError(event) {
        this.isCreatingNewRecord = false;
        console.error('Inline form error:', JSON.stringify(event.detail));
        const message =
            (event.detail && event.detail.message) || 'שגיאה ביצירת הרשומה';
        this.showToast('שגיאה', message, 'error');
    }

    get canSearch() {
        return (
            this.linkObjectType &&
            this.linkSearchTerm &&
            this.linkSearchTerm.length >= 2
        );
    }

    get hasLinkSearchResults() {
        return this.linkSearchResults && this.linkSearchResults.length > 0;
    }

    get linkButtonDisabled() {
        if (this.isLinking) return true;
        // Offer linking is multi-select — at least one offer chosen
        // satisfies the button. Other object types stay single-select.
        if (this.isOfferLink) {
            return !(this.selectedOfferIds && this.selectedOfferIds.length);
        }
        return !this.selectedLinkRecord;
    }

    get linkButtonLabel() {
        if (this.isLinking) return 'מקשר...';
        // Show the chosen-count when linking offers so the user has a
        // clear cue that the multi-select succeeded.
        if (this.isOfferLink && this.selectedOfferIds.length > 1) {
            return `קשר ${this.selectedOfferIds.length} הצעות`;
        }
        return 'קשר אימייל';
    }

    get isOfferLink() {
        return this.linkObjectType === 'ProFin__Life_Application__c';
    }

    get hasExistingLinks() {
        return this.existingLinks && this.existingLinks.length > 0;
    }

    get showLinkNotesField() {
        return (
            this.linkObjectType === 'ProFin__Life_Application__c' &&
            this.selectedLinkRecord != null
        );
    }

    handleLinkNotesChange(event) {
        this.linkNotesText = event.detail.value;
    }

    // Related Files Picker getters
    get hasRelatedFiles() {
        return this.relatedFiles && this.relatedFiles.length > 0;
    }

    // Decorate related files with current attach state so the picker can render
    // a toggle (+ to attach, × to remove) and reflect what is already in attachedFiles.
    // Files the user dismissed from the picker view are filtered out.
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
                        ? 'מצורף — לחץ על × כדי להסיר'
                        : 'הוסף לצירופים',
                    rowStyle:
                        baseRow +
                        (isAttached
                            ? ' background: #ecfdf5; border-color: #86efac;'
                            : ' background: white;')
                };
            });
    }

    // File upload record ID - use related record if available, otherwise use email record,
    // and fall back to the running user so the upload control is always rendered (e.g. in new-email mode).
    // The actual ContentDocumentLink to the email record is created server-side from contentDocumentIds.
    get fileUploadRecordId() {
        return (
            this.modalRecordId ||
            (this.selectedEmail ? this.selectedEmail.id : null) ||
            USER_ID
        );
    }

    // Related Contacts Picker getters
    get hasRelatedContacts() {
        return this.relatedContacts && this.relatedContacts.length > 0;
    }

    // Global Contact Search getters
    get hasContactSearchResults() {
        return (
            this.contactSearchResults && this.contactSearchResults.length > 0
        );
    }

    // Rich text formats for lightning-input-rich-text. "image" + "background"
    // were added so users can paste/drop images straight into the body.
    // Note: image paste also requires share-with-entity-id on the element
    // itself (see the template) — without it the inline blob has nowhere
    // to upload to and the paste silently drops.
    get richTextFormats() {
        return [
            'font',
            'size',
            'bold',
            'italic',
            'underline',
            'strike',
            'list',
            'indent',
            'align',
            'link',
            'image',
            'clean',
            'table',
            'header',
            'color',
            'background'
        ];
    }

    // Salesforce uploads pasted images as ContentVersion records linked
    // to share-with-entity-id. Prefer the related record (so the image
    // ends up on the email's record context); fall back to the running
    // user so a pasted image still lands somewhere visible to them
    // when there is no record context (e.g. composing a fresh thread
    // from the home page).
    get shareWithEntityId() {
        return this.modalRecordId || USER_ID || null;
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
        const options = [{ label: '-- בחר תבנית --', value: '' }];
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

    // Load email templates
    async loadTemplates() {
        const alreadyLoaded = this.emailTemplates.length > 0;

        if (!alreadyLoaded) {
            this.isLoadingTemplates = true;
            try {
                this.emailTemplates = await getEmailTemplates();
            } catch (error) {
                console.error('Error loading templates:', error);
                this.showToast('שגיאה', 'שגיאה בטעינת תבניות', 'error');
                this.isLoadingTemplates = false;
                return;
            } finally {
                this.isLoadingTemplates = false;
            }
        }

        // Auto-apply the user's last-used template each time the modal opens.
        // Skip if a template is already selected (user is mid-flow).
        if (this.selectedTemplateId) return;

        try {
            const lastTemplateId = await getLastUsedTemplateId();
            if (
                !lastTemplateId ||
                !this.emailTemplates.some((t) => t.id === lastTemplateId)
            ) {
                return;
            }

            const template = this.emailTemplates.find(
                (t) => t.id === lastTemplateId
            );
            const hasMergeFields = this.templateHasMergeFields(template);

            // If the template needs merge fields and we don't have a record context yet,
            // skip silent auto-apply rather than popping a record-picker modal on open.
            if (hasMergeFields && !this.modalRecordId) return;

            this.selectedTemplateId = lastTemplateId;
            await this.applyTemplate(lastTemplateId, this.modalRecordId, {
                showSuccessToast: false,
                persist: false
            });
        } catch (error) {
            console.warn('Could not auto-apply last-used template:', error);
        }
    }

    // Handle template selection
    async handleTemplateChange(event) {
        const templateId = event.detail.value;
        this.selectedTemplateId = templateId;

        if (!templateId) {
            // User deselected template - hide record picker if shown
            this.showTemplateRecordPicker = false;
            this.pendingTemplateId = null;
            return;
        }

        // Find the selected template to check if it has merge fields
        const template = this.emailTemplates.find((t) => t.id === templateId);
        const hasMergeFields = this.templateHasMergeFields(template);

        // Determine which record ID to use for merging
        let mergeRecordId = this.modalRecordId;

        // If no record context and template has merge fields, show record picker
        if (!mergeRecordId && hasMergeFields) {
            this.pendingTemplateId = templateId;
            this.showTemplateRecordPicker = true;
            this.templateMergeObjectType = '';
            this.templateMergeSearchTerm = '';
            this.templateMergeSearchResults = [];
            this.selectedTemplateRecord = null;
            return; // Wait for user to select a record
        }

        // Apply template immediately (either no merge fields or we have record context)
        await this.applyTemplate(templateId, mergeRecordId);
    }

    // Check if template content contains merge fields
    templateHasMergeFields(template) {
        if (!template) return false;

        const mergeFieldPattern = /\{![^}]+\}|\{\{\{[^}]+\}\}\}/;

        const hasInSubject =
            template.subject && mergeFieldPattern.test(template.subject);
        const hasInBody =
            template.body && mergeFieldPattern.test(template.body);
        const hasInHtmlBody =
            template.htmlBody && mergeFieldPattern.test(template.htmlBody);

        return hasInSubject || hasInBody || hasInHtmlBody;
    }

    // Object type options for template record picker (same as link modal)
    get templateMergeObjectOptions() {
        return [
            { label: 'בחר סוג אובייקט...', value: '' },
            { label: 'הצעה', value: 'ProFin__Life_Application__c' },
            { label: 'תביעה', value: 'ProFin__Claim__c' },
            { label: 'בקשת שירות', value: 'ProFin__Policy_Operation__c' },
            { label: 'איש קשר', value: 'Contact' },
            { label: 'הזדמנות מכירה', value: 'Opportunity' }
        ];
    }

    get hasTemplateSearchResults() {
        return (
            this.templateMergeSearchResults &&
            this.templateMergeSearchResults.length > 0
        );
    }

    get canSearchTemplateRecords() {
        return (
            this.templateMergeObjectType &&
            this.templateMergeSearchTerm &&
            this.templateMergeSearchTerm.length >= 2
        );
    }

    get templateRecordPickerDisabled() {
        return !this.templateMergeObjectType;
    }

    get applyTemplateButtonDisabled() {
        return this.isMergingTemplate || !this.selectedTemplateRecord;
    }

    // Handle object type change in template record picker
    handleTemplateMergeObjectChange(event) {
        this.templateMergeObjectType = event.detail.value;
        this.templateMergeSearchResults = [];
        this.selectedTemplateRecord = null;

        if (
            this.templateMergeSearchTerm &&
            this.templateMergeSearchTerm.length >= 2
        ) {
            this.performTemplateRecordSearch();
        }
    }

    // Handle search term change in template record picker
    handleTemplateMergeSearchChange(event) {
        this.templateMergeSearchTerm = event.detail.value;
        this.selectedTemplateRecord = null;

        clearTimeout(this.templateSearchTimeout);
        if (
            this.templateMergeSearchTerm &&
            this.templateMergeSearchTerm.length >= 2 &&
            this.templateMergeObjectType
        ) {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            this.templateSearchTimeout = setTimeout(() => {
                this.performTemplateRecordSearch();
            }, 300);
        } else {
            this.templateMergeSearchResults = [];
        }
    }

    // Search for records to use for template merge
    async performTemplateRecordSearch() {
        if (
            !this.templateMergeObjectType ||
            !this.templateMergeSearchTerm ||
            this.templateMergeSearchTerm.length < 2
        ) {
            return;
        }

        this.isSearchingTemplateRecords = true;

        try {
            const results = await searchRecordsForLinking({
                searchTerm: this.templateMergeSearchTerm,
                objectType: this.templateMergeObjectType
            });

            // Deduplicate results by recordId to prevent LWC key errors
            const seenIds = new Set();
            const uniqueResults = results.filter((r) => {
                if (seenIds.has(r.recordId)) {
                    return false;
                }
                seenIds.add(r.recordId);
                return true;
            });

            const baseStyle =
                'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
            const normalStyle = baseStyle + ' background: white;';

            this.templateMergeSearchResults = uniqueResults.map((r) => ({
                ...r,
                isSelected: false,
                rowStyle: normalStyle
            }));
        } catch (error) {
            console.error('Template record search error:', error);
            this.showToast('שגיאה', 'חיפוש הרשומות נכשל', 'error');
        } finally {
            this.isSearchingTemplateRecords = false;
        }
    }

    // Select a record for template merge
    handleSelectTemplateRecord(event) {
        const recordId = event.currentTarget.dataset.id;
        this.selectedTemplateRecord = this.templateMergeSearchResults.find(
            (r) => r.recordId === recordId
        );

        const baseStyle =
            'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
        const normalStyle = baseStyle + ' background: white;';
        const selectedStyle =
            baseStyle +
            ' background: #dbeafe; border-right: 3px solid #3b82f6;';

        this.templateMergeSearchResults = this.templateMergeSearchResults.map(
            (r) => ({
                ...r,
                isSelected: r.recordId === recordId,
                rowStyle: r.recordId === recordId ? selectedStyle : normalStyle
            })
        );
    }

    // Cancel template record picker
    handleCancelTemplateRecordPicker() {
        this.showTemplateRecordPicker = false;
        this.pendingTemplateId = null;
        this.selectedTemplateId = '';
        this.templateMergeObjectType = '';
        this.templateMergeSearchTerm = '';
        this.templateMergeSearchResults = [];
        this.selectedTemplateRecord = null;
    }

    // Apply template with selected record
    async handleApplyTemplateWithRecord() {
        if (!this.selectedTemplateRecord || !this.pendingTemplateId) {
            this.showToast('שגיאה', 'נא לבחור רשומה', 'error');
            return;
        }

        const recordId = this.selectedTemplateRecord.recordId;
        const templateId = this.pendingTemplateId;

        // Close the picker
        this.showTemplateRecordPicker = false;

        // Apply template
        await this.applyTemplate(templateId, recordId);

        // Clean up
        this.pendingTemplateId = null;
        this.templateMergeObjectType = '';
        this.templateMergeSearchTerm = '';
        this.templateMergeSearchResults = [];
        this.selectedTemplateRecord = null;
    }

    // ============ Files-source Record Picker (new-email mode) ============
    // Shown only when composing a new email with no record context.
    // Selecting a record links the new email to that record AND loads its files
    // into the existing "📂 קבצים מהרשומה" picker.

    get isNewMode() {
        return this.modalMode === 'new';
    }

    get showPickFilesSourceButton() {
        // Offer the picker only in new-email mode and only while no record is linked yet
        return this.isNewMode && !this.modalRecordId;
    }

    get hasFilesSourceSearchResults() {
        return (
            this.filesSourceSearchResults &&
            this.filesSourceSearchResults.length > 0
        );
    }

    get canSearchFilesSource() {
        return (
            this.filesSourceObjectType &&
            this.filesSourceSearchTerm &&
            this.filesSourceSearchTerm.length >= 2
        );
    }

    get filesSourcePickerDisabled() {
        return !this.filesSourceObjectType;
    }

    get applyFilesSourceButtonDisabled() {
        return !this.selectedFilesSourceRecord;
    }

    handleToggleFilesSourcePicker() {
        this.showFilesSourcePicker = !this.showFilesSourcePicker;
        if (this.showFilesSourcePicker) {
            this.showFilesPicker = false;
            this.showContactsPicker = false;
            this.showToContactSearch = false;
            this.showCcContactSearch = false;
        }
    }

    handleFilesSourceObjectChange(event) {
        this.filesSourceObjectType = event.detail.value;
        this.filesSourceSearchResults = [];
        this.selectedFilesSourceRecord = null;

        if (
            this.filesSourceSearchTerm &&
            this.filesSourceSearchTerm.length >= 2
        ) {
            this.performFilesSourceSearch();
        }
    }

    handleFilesSourceSearchChange(event) {
        this.filesSourceSearchTerm = event.detail.value;
        this.selectedFilesSourceRecord = null;

        clearTimeout(this.filesSourceSearchTimeout);
        if (
            this.filesSourceSearchTerm &&
            this.filesSourceSearchTerm.length >= 2 &&
            this.filesSourceObjectType
        ) {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            this.filesSourceSearchTimeout = setTimeout(() => {
                this.performFilesSourceSearch();
            }, 300);
        } else {
            this.filesSourceSearchResults = [];
        }
    }

    async performFilesSourceSearch() {
        if (
            !this.filesSourceObjectType ||
            !this.filesSourceSearchTerm ||
            this.filesSourceSearchTerm.length < 2
        ) {
            return;
        }

        this.isSearchingFilesSource = true;

        try {
            const results = await searchRecordsForLinking({
                searchTerm: this.filesSourceSearchTerm,
                objectType: this.filesSourceObjectType
            });

            const seenIds = new Set();
            const uniqueResults = results.filter((r) => {
                if (seenIds.has(r.recordId)) return false;
                seenIds.add(r.recordId);
                return true;
            });

            const baseStyle =
                'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
            const normalStyle = baseStyle + ' background: white;';

            this.filesSourceSearchResults = uniqueResults.map((r) => ({
                ...r,
                isSelected: false,
                rowStyle: normalStyle
            }));
        } catch (error) {
            console.error('Files-source record search error:', error);
            this.showToast('שגיאה', 'חיפוש הרשומות נכשל', 'error');
        } finally {
            this.isSearchingFilesSource = false;
        }
    }

    handleSelectFilesSourceRecord(event) {
        const recordId = event.currentTarget.dataset.id;
        this.selectedFilesSourceRecord = this.filesSourceSearchResults.find(
            (r) => r.recordId === recordId
        );

        const baseStyle =
            'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
        const normalStyle = baseStyle + ' background: white;';
        const selectedStyle =
            baseStyle +
            ' background: #dbeafe; border-right: 3px solid #3b82f6;';

        this.filesSourceSearchResults = this.filesSourceSearchResults.map(
            (r) => ({
                ...r,
                isSelected: r.recordId === recordId,
                rowStyle: r.recordId === recordId ? selectedStyle : normalStyle
            })
        );
    }

    handleCancelFilesSourcePicker() {
        this.showFilesSourcePicker = false;
        this.filesSourceObjectType = '';
        this.filesSourceSearchTerm = '';
        this.filesSourceSearchResults = [];
        this.selectedFilesSourceRecord = null;
    }

    async handleApplyFilesSourceRecord() {
        if (!this.selectedFilesSourceRecord) {
            this.showToast('שגיאה', 'נא לבחור רשומה', 'error');
            return;
        }

        // Linking the new email to this record makes the conversation findable
        // from the record after sending; loadRelatedFilesAndContacts() reads from modalRecordId.
        this.modalRecordId = this.selectedFilesSourceRecord.recordId;

        await this.loadRelatedFilesAndContacts();

        // Close picker and open the now-populated related-files panel
        this.showFilesSourcePicker = false;
        this.showFilesPicker = true;

        const recordName =
            this.selectedFilesSourceRecord.name || 'הרשומה הנבחרת';
        this.showToast(
            'הצלחה',
            `קבצים מ-${recordName} נטענו והאימייל יקושר אליה`,
            'success'
        );

        this.filesSourceObjectType = '';
        this.filesSourceSearchTerm = '';
        this.filesSourceSearchResults = [];
        this.selectedFilesSourceRecord = null;
    }

    // Apply template to modal fields
    async applyTemplate(templateId, recordId, options) {
        const opts = options || { showSuccessToast: true, persist: true };
        this.isMergingTemplate = true;
        try {
            const result = await mergeEmailTemplate({
                templateId: templateId,
                recordId: recordId
            });

            // Only replace subject if not forwarding
            if (result.subject && this.modalMode !== 'forward') {
                this.modalSubject = result.subject;
            }

            let templateContent = '';
            if (result.htmlBody) {
                templateContent = result.htmlBody;
            } else if (result.body) {
                templateContent = result.body.replace(/\n/g, '<br/>');
            }

            if (templateContent) {
                if (this.modalMode === 'forward' && this.modalBody) {
                    // Prepend template content above the forwarded message
                    this.modalBody =
                        templateContent + '<br/><br/>' + this.modalBody;
                } else {
                    this.modalBody = templateContent;
                }
            }

            if (opts.showSuccessToast) {
                this.showToast('הצלחה', 'התבנית הוחלה בהצלחה', 'success');
            }

            if (opts.persist) {
                try {
                    await setLastUsedTemplateId({ templateId: templateId });
                } catch (persistError) {
                    console.warn(
                        'Could not save last-used template:',
                        persistError
                    );
                }
            }
        } catch (error) {
            console.error('Error merging template:', error);
            if (opts.showSuccessToast) {
                this.showToast('שגיאה', this.getErrorMessage(error), 'error');
            }
        } finally {
            this.isMergingTemplate = false;
        }
    }

    processEmail(email) {
        const isExpanded = this.expandedEmailId === email.id;

        const isOutgoing = email.direction === 'Outbound';
        const isIncoming = !isOutgoing;

        const baseRowStyle =
            'display: flex; align-items: flex-start; padding: 1rem 1.25rem; cursor: pointer; gap: 1rem;';
        const incomingBg = 'background-color: white;';
        const outgoingBg = 'background-color: #f8fafc;';
        const expandedBg = 'background-color: #f0fdf4;';
        const normalBg = isOutgoing ? outgoingBg : incomingBg;

        const allLinks = this.emailLinkedRecordsMap.get(email.id) || [];
        const otherLinks = allLinks.map((link) => ({
            ...link,
            recordUrl: '/' + link.recordId,
            linkKey: link.recordId + '_link'
        }));

        const incomingDisplayName =
            email.fromName || email.fromAddress || 'Unknown Sender';
        const outgoingDisplayName =
            email.contactName || email.toAddress || 'Unknown Recipient';
        const displayName = isOutgoing
            ? 'אל ' + outgoingDisplayName
            : incomingDisplayName;

        // isRead is set by the server when ProFin__First_Opened_Date__c is
        // non-null. Mirrors the badge taskEmailCorrespondence uses on the
        // record page so the inbox shows the same info inline: the first
        // opener's name and timestamp once read, "לא נקרא" otherwise.
        const readBadgeText = email.isRead
            ? this.formatFirstOpenedLabel(
                  email.firstOpenedByName,
                  email.firstOpenedDate
              )
            : 'לא נקרא';
        const readBadgeStyle = email.isRead
            ? 'font-size:0.7rem;padding:0.15rem 0.5rem;border-radius:9999px;background:#ecfdf5;color:#047857;border:1px solid #6ee7b7;'
            : 'font-size:0.7rem;padding:0.15rem 0.5rem;border-radius:9999px;background:#fef3c7;color:#b45309;border:1px solid #fcd34d;font-weight:700;';

        // Note attribution derived per row: hasNote drives the block
        // shown under the email; noteButtonTitle is the tooltip on the
        // pencil icon (toggles between "add" / "edit").
        const hasNote = !!(email.note && email.note.trim().length > 0);
        const noteButtonTitle = hasNote ? 'ערוך הערה' : 'הוסף הערה';

        return {
            ...email,
            isExpanded,
            isOutgoing,
            isIncoming,
            directionIcon: isOutgoing ? 'utility:forward' : 'utility:reply',
            directionLabel: isOutgoing ? 'יוצא' : 'נכנס',
            directionBadgeStyle: isOutgoing
                ? 'background:#e0e7ff;color:#3730a3;'
                : 'background:#dcfce7;color:#15803d;',
            readBadgeText,
            readBadgeStyle,
            hasNote,
            noteButtonTitle,
            displayName,
            formattedDate: this.formatDate(email.emailDate),
            formattedTime: this.formatTime(email.emailDate),
            formattedDateTime: this.formatDateTime(email.emailDate),
            expandIcon: isExpanded
                ? 'utility:chevrondown'
                : 'utility:chevronright',
            rowStyle: baseRowStyle + (isExpanded ? expandedBg : normalBg),
            recordUrl: '/' + email.relatedRecordId,
            emailRecordUrl: '/' + email.id,
            // CC Address display
            hasCcAddress: email.ccAddress != null && email.ccAddress !== '',
            hasBccAddress: email.bccAddress != null && email.bccAddress !== '',
            // Dual link support with Hebrew labels
            hasContact: email.contactId != null,
            contactUrl: email.contactId ? '/' + email.contactId : null,
            hasPrimaryObject: email.primaryObjectId != null,
            primaryObjectUrl: email.primaryObjectId
                ? '/' + email.primaryObjectId
                : null,
            // Hebrew object labels
            primaryObjectLabel: this.getHebrewObjectLabel(
                email.primaryObjectType
            ),
            // All linked records for chip display
            otherLinkedRecords: otherLinks,
            hasOtherLinks: otherLinks.length > 0
        };
    }

    // Get Hebrew label for object type
    getHebrewObjectLabel(objectType) {
        const labels = {
            הצעה: 'הצעה',
            תביעה: 'תביעה',
            'בקשת שירות': 'בקשת שירות',
            'הצעת מחיר': 'הצעת מחיר',
            'ייעוץ פיננסי': 'ייעוץ פיננסי',
            חשבון: 'חשבון',
            'איש קשר': 'איש קשר'
        };
        return labels[objectType] || objectType;
    }

    // Updated formatDate - always show date, no relative "Today"/"Yesterday"
    formatDate(dateValue) {
        if (!dateValue) return '';
        const date = new Date(dateValue);
        return date.toLocaleDateString('he-IL', {
            month: 'short',
            day: 'numeric'
        });
    }

    formatTime(dateValue) {
        if (!dateValue) return '';
        const date = new Date(dateValue);
        return date.toLocaleTimeString('he-IL', {
            hour: '2-digit',
            minute: '2-digit'
        });
    }

    formatDateTime(dateValue) {
        if (!dateValue) return '';
        const date = new Date(dateValue);
        return date.toLocaleDateString('he-IL', {
            weekday: 'long',
            month: 'long',
            day: 'numeric',
            year: 'numeric',
            hour: 'numeric',
            minute: '2-digit'
        });
    }

    // "נקרא ע״י <user> · <date> <time>" — short label that fits next to the
    // direction badge in the inbox row. Falls back gracefully if either
    // value is missing so the helper never throws and breaks the render.
    formatFirstOpenedLabel(userName, dateValue) {
        const who = userName ? `נקרא ע״י ${userName}` : 'נקרא';
        if (!dateValue) return who;
        const d = new Date(dateValue);
        const when = d.toLocaleDateString('he-IL', {
            month: 'short',
            day: 'numeric',
            hour: '2-digit',
            minute: '2-digit'
        });
        return `${who} · ${when}`;
    }

    // Note editor — open/close + save handlers wired to the pencil icon
    // next to each email row. The click is stopped from propagating to
    // the row's onclick (which would toggle the reading pane).
    handleOpenNoteEditor(event) {
        if (event && event.stopPropagation) {
            event.stopPropagation();
        }
        const emailId = event.currentTarget.dataset.id;
        const target = (this.emails || []).find((e) => e.id === emailId);
        this.noteEditorEmailId = emailId;
        this.noteDraft = target && target.note ? target.note : '';
        this.noteEditorOpen = true;
    }

    handleNoteDraftChange(event) {
        this.noteDraft = event.target.value;
    }

    handleCloseNoteEditor() {
        this.noteEditorOpen = false;
        this.noteEditorEmailId = null;
        this.noteDraft = '';
        this.noteSaving = false;
    }

    async handleSaveNote() {
        if (!this.noteEditorEmailId) {
            this.handleCloseNoteEditor();
            return;
        }
        this.noteSaving = true;
        try {
            await saveEmailNote({
                emailCorrespondenceId: this.noteEditorEmailId,
                note: this.noteDraft || ''
            });
            const savedId = this.noteEditorEmailId;
            const newNote = this.noteDraft || '';
            this.emails = (this.emails || []).map((e) => {
                return e.id === savedId
                    ? {
                          ...e,
                          note: newNote,
                          hasNote: !!(newNote && newNote.trim().length > 0),
                          noteButtonTitle:
                              newNote && newNote.trim().length > 0
                                  ? 'ערוך הערה'
                                  : 'הוסף הערה'
                      }
                    : e;
            });
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'נשמר',
                    message: 'ההערה נשמרה',
                    variant: 'success'
                })
            );
            this.handleCloseNoteEditor();
        } catch (err) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה',
                    message:
                        (err && err.body && err.body.message) ||
                        'שמירת ההערה נכשלה',
                    variant: 'error'
                })
            );
            this.noteSaving = false;
        }
    }

    formatQuotedDateTime(dateValue) {
        if (!dateValue) return '';
        const date = new Date(dateValue);
        return date.toLocaleDateString('he-IL', {
            weekday: 'short',
            month: 'short',
            day: 'numeric',
            year: 'numeric',
            hour: 'numeric',
            minute: '2-digit'
        });
    }

    renderedCallback() {
        const bodyContainer = this.template.querySelector('.email-html-body');
        if (bodyContainer) {
            // eslint-disable-next-line @lwc/lwc/no-inner-html
            bodyContainer.innerHTML =
                (this.selectedEmailRecord && this.selectedEmailRecord.body) ||
                '';
        }

        if (this.showEmailModal && this.modalQuotedText) {
            const quotedContainer = this.template.querySelector(
                '.quoted-text-container'
            );
            if (quotedContainer) {
                let displayText = this.modalQuotedText;
                displayText = displayText
                    .replace(/<br><br><div[^>]*>/, '')
                    .replace(/<\/div>$/, '');
                // eslint-disable-next-line @lwc/lwc/no-inner-html
                quotedContainer.innerHTML = displayText;
            }
        }
    }

    handleTimeFilterChange(event) {
        this.timeFilter = event.detail.value;
        this.loadEmails();
    }

    handleObjectFilterChange(event) {
        this.objectFilter = event.detail.value;
        this.loadEmails();
    }

    handleDirectionFilterChange(event) {
        this.directionFilter = event.detail.value;
        this.expandedEmailId = null;
        this.loadEmails();
    }

    handleRefresh() {
        this.loadEmails();
    }

    handleToggleExpand(event) {
        const emailId = event.currentTarget.dataset.id;
        const wasCollapsed = this.expandedEmailId !== emailId;
        this.expandedEmailId =
            this.expandedEmailId === emailId ? null : emailId;
        this.emails = this.emails.map((email) => this.processEmail(email));
        this.selectedFileIds = [];
        this.loadSelectedEmailFiles();

        if (wasCollapsed) {
            const email = this.emails.find((e) => e.id === emailId);
            if (email && !email.isRead) {
                markEmailOpened({ emailCorrespondenceId: emailId })
                    .then(() => {
                        this.emails = this.emails.map((e) => {
                            if (e.id !== emailId) return e;
                            return this.processEmail({
                                ...e,
                                isRead: true,
                                firstOpenedDate: new Date().toISOString(),
                                firstOpenedByName: this.currentUserName
                            });
                        });
                    })
                    .catch((err) => {
                        console.error('markEmailOpened failed:', err);
                    });
            }
        }
    }

    async loadSelectedEmailFiles() {
        const email = this.selectedEmailRecord;
        if (
            !email ||
            !email.attachmentIds ||
            email.attachmentIds.length === 0
        ) {
            this.selectedEmailFiles = [];
            return;
        }
        this.isLoadingSelectedFiles = true;
        try {
            const files = await getFilesByIds({
                contentDocumentIds: email.attachmentIds
            });
            this.selectedEmailFiles = (files || []).map((f) => ({
                ...f,
                downloadUrl:
                    '/sfc/servlet.shepherd/document/download/' +
                    f.contentDocumentId
            }));
        } catch (error) {
            console.error('Error loading attachment details', error);
            this.selectedEmailFiles = [];
        } finally {
            this.isLoadingSelectedFiles = false;
        }
    }

    get selectedEmailRecord() {
        if (!this.expandedEmailId) return null;
        return this.emails.find((e) => e.id === this.expandedEmailId) || null;
    }

    get hasSelectedEmail() {
        return this.selectedEmailRecord !== null;
    }

    get hasSelectedEmailFiles() {
        return this.selectedEmailFiles && this.selectedEmailFiles.length > 0;
    }

    // ============ File-to-Record Linking ============

    get displayedSelectedEmailFiles() {
        return (this.selectedEmailFiles || []).map((f) => {
            const isSelected = this.selectedFileIds.includes(
                f.contentDocumentId
            );
            return {
                ...f,
                isFileSelected: isSelected,
                fileChipStyle:
                    'display: flex; align-items: center; gap: 0.5rem; padding: 0.5rem 0.75rem; border: 1px solid ' +
                    (isSelected ? '#3b82f6' : '#e2e8f0') +
                    '; background: ' +
                    (isSelected ? '#eff6ff' : '#f8fafc') +
                    '; border-radius: 6px; font-size: 0.85rem; max-width: 300px;'
            };
        });
    }

    get hasSelectedFiles() {
        return this.selectedFileIds.length > 0;
    }

    get fileLinkDisabledByNoSelection() {
        return this.selectedFileIds.length === 0;
    }

    get selectedFilesCount() {
        return this.selectedFileIds.length;
    }

    get bulkLinkLabel() {
        const n = this.selectedFileIds.length;
        return n > 0 ? `שייך קבצים (${n})` : 'שייך קבצים';
    }

    get allFilesSelected() {
        return (
            this.hasSelectedEmailFiles &&
            this.selectedFileIds.length === this.selectedEmailFiles.length
        );
    }

    get selectAllLabel() {
        return this.allFilesSelected ? 'בטל בחירת הכל' : 'בחר הכל';
    }

    get fileLinkObjectTypeOptions() {
        return this.linkObjectTypeOptions;
    }

    get fileLinkDisabledObjectType() {
        return !this.fileLinkObjectType;
    }

    get canSearchFileLink() {
        return (
            this.fileLinkObjectType &&
            this.fileLinkSearchTerm &&
            this.fileLinkSearchTerm.length >= 2
        );
    }

    get hasFileLinkSearchResults() {
        return (
            this.fileLinkSearchResults && this.fileLinkSearchResults.length > 0
        );
    }

    get fileLinkButtonDisabled() {
        return this.isLinkingFiles || !this.selectedFileLinkRecord;
    }

    get fileLinkButtonLabel() {
        if (this.isLinkingFiles) return 'משייך...';
        const n = this.fileLinkDocumentIds.length;
        return n > 1 ? `שייך ${n} קבצים` : 'שייך קובץ';
    }

    get fileLinkModalTitle() {
        const n = this.fileLinkDocumentIds.length;
        return n > 1 ? `📎 שייך ${n} קבצים לרשומה` : '📎 שייך קובץ לרשומה';
    }

    handleFilePreview(event) {
        event.stopPropagation();
        const contentDocumentId = event.currentTarget.dataset.id;
        if (!contentDocumentId) return;
        this[NavigationMixin.Navigate]({
            type: 'standard__namedPage',
            attributes: { pageName: 'filePreview' },
            state: { selectedRecordId: contentDocumentId }
        });
    }

    handleToggleFileSelected(event) {
        event.stopPropagation();
        const docId = event.currentTarget.dataset.id;
        if (!docId) return;
        if (this.selectedFileIds.includes(docId)) {
            this.selectedFileIds = this.selectedFileIds.filter(
                (id) => id !== docId
            );
        } else {
            this.selectedFileIds = [...this.selectedFileIds, docId];
        }
    }

    handleToggleSelectAllFiles() {
        if (this.allFilesSelected) {
            this.selectedFileIds = [];
        } else {
            this.selectedFileIds = this.selectedEmailFiles.map(
                (f) => f.contentDocumentId
            );
        }
    }

    handleLinkSingleFile(event) {
        event.stopPropagation();
        event.preventDefault();
        const docId = event.currentTarget.dataset.id;
        if (!docId) return;
        this.openFileLinkModal([docId]);
    }

    handleLinkSelectedFiles() {
        if (!this.hasSelectedFiles) {
            this.showToast('מידע', 'בחר לפחות קובץ אחד לשיוך', 'info');
            return;
        }
        this.openFileLinkModal([...this.selectedFileIds]);
    }

    openFileLinkModal(documentIds) {
        this.fileLinkDocumentIds = documentIds;
        this.fileLinkObjectType = '';
        this.fileLinkSearchTerm = '';
        this.fileLinkSearchResults = [];
        this.selectedFileLinkRecord = null;
        this.isSearchingFileLink = false;
        this.isLinkingFiles = false;
        this.showFileLinkModal = true;
    }

    handleCloseFileLinkModal() {
        this.showFileLinkModal = false;
        this.fileLinkDocumentIds = [];
        this.fileLinkObjectType = '';
        this.fileLinkSearchTerm = '';
        this.fileLinkSearchResults = [];
        this.selectedFileLinkRecord = null;
        this.isSearchingFileLink = false;
        this.isLinkingFiles = false;
    }

    handleFileLinkObjectTypeChange(event) {
        this.fileLinkObjectType = event.detail.value;
        this.fileLinkSearchResults = [];
        this.selectedFileLinkRecord = null;

        if (this.fileLinkSearchTerm && this.fileLinkSearchTerm.length >= 2) {
            this.performFileLinkSearch();
        }
    }

    handleFileLinkSearchTermChange(event) {
        this.fileLinkSearchTerm = event.detail.value;
        this.selectedFileLinkRecord = null;

        clearTimeout(this.fileLinkSearchTimeout);
        if (
            this.fileLinkSearchTerm &&
            this.fileLinkSearchTerm.length >= 2 &&
            this.fileLinkObjectType
        ) {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            this.fileLinkSearchTimeout = setTimeout(() => {
                this.performFileLinkSearch();
            }, 300);
        } else {
            this.fileLinkSearchResults = [];
        }
    }

    async performFileLinkSearch() {
        if (
            !this.fileLinkObjectType ||
            !this.fileLinkSearchTerm ||
            this.fileLinkSearchTerm.length < 2
        ) {
            return;
        }
        this.isSearchingFileLink = true;
        try {
            const results = await searchRecordsForLinking({
                searchTerm: this.fileLinkSearchTerm,
                objectType: this.fileLinkObjectType
            });
            const baseStyle =
                'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
            const normalStyle = baseStyle + ' background: white;';

            const seen = new Set();
            this.fileLinkSearchResults = results
                .filter((r) => {
                    if (seen.has(r.recordId)) return false;
                    seen.add(r.recordId);
                    return true;
                })
                .map((r) => ({
                    ...r,
                    isSelected: false,
                    rowStyle: normalStyle
                }));
        } catch (error) {
            console.error('File link search error:', error);
            this.showToast('שגיאה', 'חיפוש הרשומות נכשל', 'error');
        } finally {
            this.isSearchingFileLink = false;
        }
    }

    handleSelectFileLinkRecord(event) {
        const recordId = event.currentTarget.dataset.id;
        this.selectedFileLinkRecord = this.fileLinkSearchResults.find(
            (r) => r.recordId === recordId
        );
        const baseStyle =
            'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
        const normalStyle = baseStyle + ' background: white;';
        const selectedStyle =
            baseStyle +
            ' background: #dbeafe; border-right: 3px solid #3b82f6;';

        this.fileLinkSearchResults = this.fileLinkSearchResults.map((r) => ({
            ...r,
            isSelected: r.recordId === recordId,
            rowStyle: r.recordId === recordId ? selectedStyle : normalStyle
        }));
    }

    async handleConfirmFileLink() {
        if (
            !this.selectedFileLinkRecord ||
            !this.fileLinkDocumentIds ||
            this.fileLinkDocumentIds.length === 0
        ) {
            this.showToast('שגיאה', 'נא לבחור רשומה לשיוך', 'error');
            return;
        }
        this.isLinkingFiles = true;
        try {
            const created = await linkFilesToRecord({
                contentDocumentIds: this.fileLinkDocumentIds,
                targetRecordId: this.selectedFileLinkRecord.recordId
            });
            const total = this.fileLinkDocumentIds.length;
            const skipped = total - created;
            let msg;
            if (created === 0) {
                msg = 'הקבצים כבר משויכים לרשומה זו';
            } else if (skipped > 0) {
                msg = `${created} קבצים שויכו, ${skipped} כבר היו משויכים`;
            } else {
                msg =
                    created === 1
                        ? 'הקובץ שויך בהצלחה'
                        : `${created} קבצים שויכו בהצלחה`;
            }
            this.showToast('הצלחה', msg, 'success');

            // Clear selection only for files we just linked
            const justLinked = new Set(this.fileLinkDocumentIds);
            this.selectedFileIds = this.selectedFileIds.filter(
                (id) => !justLinked.has(id)
            );

            this.handleCloseFileLinkModal();
        } catch (error) {
            console.error('File link error:', error);
            this.showToast('שגיאה', this.getErrorMessage(error), 'error');
            this.isLinkingFiles = false;
        }
    }

    handleRecordClick(event) {
        event.stopPropagation();
    }

    handleEmailRecordClick(event) {
        event.stopPropagation();
        const emailId = event.currentTarget.dataset.id;

        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: emailId,
                objectApiName: 'ProFin__Email_Correspondence__c',
                actionName: 'view'
            }
        });
    }

    // ============ Reply Handler ============
    async handleNewEmail(event) {
        if (event) event.stopPropagation();
        this.selectedEmail = null;
        this.modalMode = 'new';
        this.resetModalFields();
        this.modalRecordId = null;

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        this.loadTemplates();
        this.showEmailModal = true;
    }

    async handleReply(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.id === emailId);
        if (!email) return;

        this.selectedEmail = email;
        this.modalMode = 'reply';
        this.resetModalFields();

        // To field is editable - pre-fill with original sender
        this.modalToAddress = email.fromAddress || '';
        this.modalRecordId = email.relatedRecordId;

        let cleanSubject = this.stripPrefixesFromSubject(email.subject || '');
        this.modalSubject = 'Re: ' + cleanSubject;

        this.modalQuotedText = this.buildQuotedText(email);

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        // Load related files and contacts for the modal
        await this.loadRelatedFilesAndContacts();

        // Load email templates
        this.loadTemplates();

        this.showEmailModal = true;
    }

    // ============ Reply All Handler ============
    async handleReplyAll(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.id === emailId);
        if (!email) return;

        this.selectedEmail = email;
        this.modalMode = 'replyAll';
        this.resetModalFields();

        // To field: original sender
        this.modalToAddress = email.fromAddress || '';

        // CC field: all original recipients (To + CC) minus current user's address
        const ccEmails = this.buildReplyAllCc(email);
        this.modalCcAddress = ccEmails;

        this.modalRecordId = email.relatedRecordId;

        let cleanSubject = this.stripPrefixesFromSubject(email.subject || '');
        this.modalSubject = 'Re: ' + cleanSubject;

        this.modalQuotedText = this.buildQuotedText(email);

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        // Load related files and contacts for the modal
        await this.loadRelatedFilesAndContacts();

        // Load email templates
        this.loadTemplates();

        this.showEmailModal = true;
    }

    // Build CC field for Reply All
    buildReplyAllCc(email) {
        const allRecipients = new Set();

        // Add original To addresses
        if (email.toAddress) {
            email.toAddress.split(/[,;]/).forEach((addr) => {
                const trimmed = addr.trim().toLowerCase();
                if (trimmed) allRecipients.add(trimmed);
            });
        }

        // Add original CC addresses
        if (email.ccAddress) {
            email.ccAddress.split(/[,;]/).forEach((addr) => {
                const trimmed = addr.trim().toLowerCase();
                if (trimmed) allRecipients.add(trimmed);
            });
        }

        // Remove the original sender (they go in To field)
        if (email.fromAddress) {
            allRecipients.delete(email.fromAddress.toLowerCase());
        }

        return Array.from(allRecipients).join(', ');
    }

    // ============ Forward Handler ============
    async handleForward(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.id === emailId);
        if (!email) return;

        this.selectedEmail = email;
        this.modalMode = 'forward';
        this.resetModalFields();

        // To field is empty and editable for forward
        this.modalToAddress = '';
        this.modalRecordId = email.relatedRecordId;

        let cleanSubject = this.stripPrefixesFromSubject(email.subject || '');
        this.modalSubject = 'Fwd: ' + cleanSubject;

        // Forward includes original email body with truncation
        this.modalBody = this.buildForwardedBody(email);

        // Include original email's attachments when forwarding
        if (email.attachmentIds && email.attachmentIds.length > 0) {
            this.attachedFiles = await this.loadAttachmentDetails(
                email.attachmentIds
            );
        }

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        // Load related files and contacts for the modal
        await this.loadRelatedFilesAndContacts();

        // Load email templates
        this.loadTemplates();

        this.showEmailModal = true;
    }

    // Build forwarded email body with truncation
    buildForwardedBody(email) {
        const senderName = email.fromName || email.fromAddress || 'Unknown';
        const dateStr = this.formatQuotedDateTime(
            email.emailDate || email.createdDate
        );

        let forwardHeader = `<br/><br/>---------- הודעה מועברת ---------<br/>`;
        forwardHeader += `<strong>מאת:</strong> ${senderName} &lt;${email.fromAddress || ''}&gt;<br/>`;
        forwardHeader += `<strong>תאריך:</strong> ${dateStr}<br/>`;
        forwardHeader += `<strong>נושא:</strong> ${email.subject || ''}<br/>`;
        if (email.toAddress) {
            forwardHeader += `<strong>אל:</strong> ${email.toAddress}<br/>`;
        }
        if (email.ccAddress) {
            forwardHeader += `<strong>העתק:</strong> ${email.ccAddress}<br/>`;
        }
        forwardHeader += `<br/>`;

        let originalBody = email.body || '';

        // Calculate available space for body
        const headerLength = forwardHeader.length;
        const truncationMarker =
            '<br/><br/><em style="color: #666;">[...earlier messages truncated...]</em>';
        const availableSpace =
            BODY_CHAR_LIMIT - headerLength - truncationMarker.length - 1000; // Buffer

        // Truncate from the OLDEST part (end of forwarded chain) first
        if (originalBody.length > availableSpace) {
            // Find forwarded message markers and truncate oldest
            const forwardMarkers = [
                '---------- Forwarded message ---------',
                '---------- הודעה מועברת ---------',
                '-------- Original Message --------',
                'Begin forwarded message:'
            ];

            let truncatePos = availableSpace;

            // Look for the earliest forward marker within the truncation zone
            for (const marker of forwardMarkers) {
                const pos = originalBody.lastIndexOf(marker);
                if (pos > 0 && pos < availableSpace) {
                    truncatePos = pos;
                    break;
                }
            }

            originalBody =
                originalBody.substring(0, truncatePos) + truncationMarker;
        }

        return forwardHeader + originalBody;
    }

    // Load attachment details from Content Document IDs (for forwarding)
    async loadAttachmentDetails(contentDocumentIds) {
        if (!contentDocumentIds || contentDocumentIds.length === 0) {
            return [];
        }

        try {
            const files = await getFilesByIds({
                contentDocumentIds: contentDocumentIds
            });
            return files.map((file) => ({
                documentId: file.contentDocumentId,
                name: file.fullName || file.title
            }));
        } catch (error) {
            console.error('Error loading attachment details:', error);
            return [];
        }
    }

    // Load related files and contacts for the reply/forward modal
    async loadRelatedFilesAndContacts() {
        const recordIdToUse = this.modalRecordId;

        if (!recordIdToUse) {
            this.relatedFiles = [];
            this.relatedContacts = [];
            return;
        }

        // Load files
        try {
            this.relatedFiles = await getRelatedFiles({
                recordId: recordIdToUse
            });
        } catch (error) {
            console.error('Error loading related files:', error);
            this.relatedFiles = [];
        }

        // Load contacts
        try {
            this.relatedContacts = await getRelatedContacts({
                recordId: recordIdToUse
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
        }
    }

    // Toggle Related Contacts Picker (for record-related contacts)
    handleToggleContactsPicker() {
        this.showContactsPicker = !this.showContactsPicker;
        if (this.showContactsPicker) {
            this.showFilesPicker = false;
            this.showToContactSearch = false;
            this.showCcContactSearch = false;
        }
    }

    // ============ Global Contact Search (Option C) ============

    handleToggleToContactSearch() {
        this.showToContactSearch = !this.showToContactSearch;
        if (this.showToContactSearch) {
            this.showCcContactSearch = false;
            this.showFilesPicker = false;
            this.showContactsPicker = false;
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
            this.contactSearchTerm = '';
            this.contactSearchResults = [];
        }
    }

    handleContactSearchChange(event) {
        this.contactSearchTerm = event.detail.value;

        // Clear previous timeout
        if (this.contactSearchTimeout) {
            clearTimeout(this.contactSearchTimeout);
        }

        // Debounce search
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

            this.contactSearchResults = results.map((c) => ({
                ...c,
                displayLabel: `${c.name} (${c.email})`,
                accountInfo: c.accountName ? ` - ${c.accountName}` : ''
            }));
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
            // Append to To field
            let currentTo = this.modalToAddress || '';
            if (currentTo.trim() !== '') {
                if (
                    !currentTo
                        .toLowerCase()
                        .includes(contact.email.toLowerCase())
                ) {
                    currentTo += ', ' + contact.email;
                } else {
                    this.showToast('מידע', 'כתובת זו כבר קיימת', 'info');
                    return;
                }
            } else {
                currentTo = contact.email;
            }
            this.modalToAddress = currentTo;
            this.showToast('הצלחה', `${contact.name} נוסף`, 'success');
        }
    }

    handleSelectContactForCc(event) {
        const contactId = event.currentTarget.dataset.id;
        const contact = this.contactSearchResults.find(
            (c) => c.contactId === contactId
        );

        if (contact && contact.email) {
            // Append to CC field
            let currentCc = this.modalCcAddress || '';
            if (currentCc.trim() !== '') {
                if (
                    !currentCc
                        .toLowerCase()
                        .includes(contact.email.toLowerCase())
                ) {
                    currentCc += ', ' + contact.email;
                } else {
                    this.showToast('מידע', 'כתובת זו כבר קיימת בהעתק', 'info');
                    return;
                }
            } else {
                currentCc = contact.email;
            }
            this.modalCcAddress = currentCc;
            this.showToast('הצלחה', `${contact.name} נוסף להעתק`, 'success');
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
            this.showToast('מידע', 'קובץ זה כבר צורף', 'info');
            return;
        }

        if (file.contentSize && file.contentSize > MAX_FILE_SIZE) {
            const sizeMB = (file.contentSize / 1048576).toFixed(1);
            this.showToast(
                'אזהרה',
                `הקובץ "${file.fullName}" (${sizeMB} MB) חורג ממגבלת 25MB ולא ניתן לצרפו.`,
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
        this.showToast('הצלחה', `הקובץ "${file.fullName}" צורף`, 'success');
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

        // If the file was already attached, also remove it from the send list
        const wasAttached = this.attachedFiles.some(
            (f) => f.documentId === contentDocumentId
        );
        if (wasAttached) {
            this.attachedFiles = this.attachedFiles.filter(
                (f) => f.documentId !== contentDocumentId
            );
        }
    }

    // Select a related contact to add to CC (from record-related contacts)
    handleSelectContact(event) {
        const contactId = event.currentTarget.dataset.id;
        const contact = this.relatedContacts.find(
            (c) => c.contactId === contactId
        );

        if (contact && contact.email) {
            // Add to CC field
            let currentCc = this.modalCcAddress || '';
            if (currentCc.trim() !== '') {
                // Check if email already exists in CC
                if (
                    !currentCc
                        .toLowerCase()
                        .includes(contact.email.toLowerCase())
                ) {
                    currentCc += ', ' + contact.email;
                } else {
                    this.showToast('מידע', 'כתובת זו כבר קיימת בהעתק', 'info');
                    return;
                }
            } else {
                currentCc = contact.email;
            }
            this.modalCcAddress = currentCc;
            this.showToast('הצלחה', `${contact.name} נוסף להעתק`, 'success');
        }
    }

    stripPrefixesFromSubject(subject) {
        if (!subject) return '';
        let cleaned = subject.replace(/\s*[a-zA-Z0-9]{18}\s*/g, ' ');
        cleaned = cleaned.replace(/\s*[a-zA-Z0-9]{15}\s*/g, ' ');
        cleaned = cleaned.replace(/\b(re|fwd):\s*/gi, '').trim();
        cleaned = cleaned
            .replace(/[a-zA-Z0-9]{15,18}\s+Sandbox:?\s*/gi, '')
            .trim();
        cleaned = cleaned.replace(/\s{2,}/g, ' ').trim();
        return cleaned;
    }

    buildQuotedText(email) {
        const dateStr = this.formatQuotedDateTime(
            email.emailDate || email.createdDate
        );
        const senderName = email.fromName || email.fromAddress || 'Unknown';
        let quotedBody = email.body || '';
        if (quotedBody.length > 10000) {
            quotedBody =
                quotedBody.substring(0, 10000) +
                '\n\n[...content truncated...]';
        }
        return `On ${dateStr}, ${senderName} wrote:\n\n${quotedBody}`;
    }

    loadFromAddresses(addresses) {
        if (addresses && addresses.length > 0) {
            this.fromAddressOptions = addresses.map((addr) => {
                this.fromAddressMap.set(
                    addr.address,
                    addr.orgWideEmailAddressId
                );
                return { label: addr.label, value: addr.address };
            });
            this.modalFromAddress = this.fromAddressOptions[0].value;
        }
    }

    resetModalFields() {
        this.modalToAddress = '';
        this.modalCcAddress = '';
        this.modalBccAddress = '';
        this.modalSubject = '';
        this.modalBody = '';
        this.modalQuotedText = '';
        this.attachedFiles = [];
        this.isSending = false;
        this.showFilesPicker = false;
        this.showContactsPicker = false;
        this.showToContactSearch = false;
        this.showCcContactSearch = false;
        this.contactSearchTerm = '';
        this.contactSearchResults = [];
        this.relatedFiles = [];
        this.hiddenRelatedFileIds = [];
        this.relatedContacts = [];
        // Reset template selection
        this.selectedTemplateId = '';
        this.isMergingTemplate = false;
        // Reset template record picker
        this.showTemplateRecordPicker = false;
        this.pendingTemplateId = null;
        this.templateMergeObjectType = '';
        this.templateMergeSearchTerm = '';
        this.templateMergeSearchResults = [];
        this.selectedTemplateRecord = null;
        // Reset files-source record picker
        this.showFilesSourcePicker = false;
        this.filesSourceObjectType = '';
        this.filesSourceSearchTerm = '';
        this.filesSourceSearchResults = [];
        this.selectedFilesSourceRecord = null;
    }

    handleModalFromChange(event) {
        this.modalFromAddress = event.detail.value;
    }
    handleModalToChange(event) {
        this.modalToAddress = event.detail.value;
    }
    handleModalCcChange(event) {
        this.modalCcAddress = event.detail.value;
    }

    handleModalBccChange(event) {
        this.modalBccAddress = event.detail.value;
    }

    handleModalSubjectChange(event) {
        this.modalSubject = event.detail.value;
    }

    // Handle rich text editor change
    handleRichTextChange(event) {
        this.modalBody = event.target.value;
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
                this.showToast(
                    'אזהרה',
                    `הקבצים הבאים חורגים ממגבלת 25MB ולא צורפו: ${names}`,
                    'warning'
                );
            }

            if (validFiles.length > 0 && rejectedFiles.length === 0) {
                // Only show success if no warnings were shown
                // (avoids double-toast when some files pass and some fail)
            }
        } catch (error) {
            console.error('Error validating file sizes:', error);
            // Fallback: attach all files without size validation
            const newFiles = uploadedFiles.map((file) => ({
                documentId: file.documentId,
                name: file.name
            }));
            this.attachedFiles = [...this.attachedFiles, ...newFiles];
        }
    }

    handleRemoveFile(event) {
        const documentId = event.currentTarget.dataset.id;
        this.attachedFiles = this.attachedFiles.filter(
            (file) => file.documentId !== documentId
        );
    }

    handleCloseModal() {
        this.showEmailModal = false;
        this.resetModalFields();
        this.selectedEmail = null;
    }

    extractVersionId(src) {
        // /sfc/servlet.shepherd/version/rendition/previewImage/{VersionId}/...
        // or /sfc/servlet.shepherd/version/download/{VersionId}/...
        const shepherdMatch = src.match(
            /servlet\.shepherd\/version\/(?:rendition\/previewImage|download)\/([A-Za-z0-9]{15,18})/
        );
        if (shepherdMatch) return shepherdMatch[1];
        // /servlet/rtaImage?...&refid={VersionId}
        try {
            const urlObj = new URL(src, window.location.origin);
            const refid = urlObj.searchParams.get('refid');
            if (refid && /^[A-Za-z0-9]{15,18}$/.test(refid)) return refid;
        } catch (e) { /* ignore */ }
        return null;
    }

    async resolveInlineImages(htmlBody) {
        if (!htmlBody || !htmlBody.includes('<img')) return htmlBody;
        const doc = new DOMParser().parseFromString(htmlBody, 'text/html');
        const imgs = Array.from(doc.querySelectorAll('img[src]'));

        // Build map: ContentVersionId → [img elements]
        const versionIdMap = new Map();
        imgs.forEach((img) => {
            const src = img.getAttribute('src');
            if (!src || src.startsWith('data:')) return;
            const vid = this.extractVersionId(src);
            if (vid) {
                if (!versionIdMap.has(vid)) versionIdMap.set(vid, []);
                versionIdMap.get(vid).push(img);
            }
        });

        if (versionIdMap.size === 0) return htmlBody;

        try {
            const base64Map = await getBase64ForVersionIds({
                versionIds: Array.from(versionIdMap.keys())
            });
            for (const [vid, imgEls] of versionIdMap) {
                const dataUri = base64Map[vid];
                if (dataUri) imgEls.forEach((img) => img.setAttribute('src', dataUri));
            }
        } catch (e) {
            console.error('resolveInlineImages Apex error:', e);
        }

        return doc.body.innerHTML;
    }

    async handleSendEmail() {
        if (!this.modalToAddress || this.modalToAddress.trim() === '') {
            this.showToast('שגיאה', 'נא להזין כתובת אימייל של הנמען.', 'error');
            return;
        }
        if (!this.modalSubject || this.modalSubject.trim() === '') {
            this.showToast('שגיאה', 'נא להזין נושא.', 'error');
            return;
        }
        if (
            this.isReplyMode &&
            (!this.modalBody ||
                this.stripHtmlContent(this.modalBody).trim() === '')
        ) {
            this.showToast('שגיאה', 'נא להזין הודעת תשובה.', 'error');
            return;
        }

        this.isSending = true;

        try {
            const orgWideEmailAddressId = this.fromAddressMap.get(
                this.modalFromAddress
            );
            const contentDocumentIds = this.attachedFiles.map(
                (file) => file.documentId
            );

            let fullBody = this.modalBody || '';
            if (this.isReplyMode && this.modalQuotedText) {
                const quotedHtml =
                    '<br/><br/><div style="border-right: 2px solid #ccc; padding-right: 10px; color: #666;">' +
                    this.modalQuotedText.replace(/\n/g, '<br/>') +
                    '</div>';
                fullBody = fullBody + quotedHtml;
            }

            const inReplyToId = this.isReplyMode ? this.selectedEmail.id : null;

            const sentId = await sendEmail({
                recordId: this.modalRecordId,
                toAddress: this.modalToAddress,
                ccAddress: this.modalCcAddress || null,
                bccAddress: this.modalBccAddress || null,
                subject: this.modalSubject,
                body: fullBody,
                isHtml: true,
                orgWideEmailAddressId: orgWideEmailAddressId || null,
                contentDocumentIds:
                    contentDocumentIds.length > 0 ? contentDocumentIds : null,
                inReplyToId: inReplyToId
            });

            if (!sentId) {
                // Apex מחזיר null כשהשליחה בפועל נכשלה (למשל דומיין שולח לא מאומת).
                // הסיבה נמצאת ביומן ההודעות — לא מציגים הודעת הצלחה שגויה.
                this.showToast(
                    'שגיאה',
                    'המייל לא נשלח. הניסיון תועד — בדקו את יומן ההודעות לסיבה.',
                    'error'
                );
                return;
            }

            let successMsg = 'האימייל נשלח בהצלחה';
            if (this.modalMode === 'reply') successMsg = 'התשובה נשלחה בהצלחה';
            else if (this.modalMode === 'replyAll')
                successMsg = 'התשובה לכולם נשלחה בהצלחה';
            else if (this.modalMode === 'forward')
                successMsg = 'האימייל הועבר בהצלחה';

            this.showToast('הצלחה', successMsg, 'success');
            this.handleCloseModal();

            this.loadEmails();
        } catch (error) {
            console.error('Error sending email:', error);
            this.showToast('שגיאה', this.getErrorMessage(error), 'error');
        } finally {
            this.isSending = false;
        }
    }

    handleDragOver(event) {
        event.preventDefault();
        event.dataTransfer.dropEffect = 'copy';
        this.isDragOver = true;
    }

    handleDragLeave(event) {
        if (!event.currentTarget.contains(event.relatedTarget)) {
            this.isDragOver = false;
        }
    }

    async handleDrop(event) {
        event.preventDefault();
        this.isDragOver = false;

        const files = Array.from(event.dataTransfer.files);
        if (!files.length) return;

        const MAX_BYTES = 4 * 1024 * 1024; // 4 MB — Apex sync heap limit
        const oversized = files.filter((f) => f.size > MAX_BYTES);
        if (oversized.length) {
            const names = oversized.map((f) => f.name).join(', ');
            this.showToast(
                'קובץ גדול מדי',
                `הקבצים הבאים עולים על 4MB ויש לצרפם דרך כפתור "קבצים מצורפים": ${names}`,
                'warning'
            );
            return;
        }

        this.isUploadingDrop = true;
        try {
            for (const file of files) {
                // eslint-disable-next-line no-await-in-loop
                const base64 = await this.readFileAsBase64(file);
                // eslint-disable-next-line no-await-in-loop
                const contentDocumentId = await uploadBase64File({
                    base64Data: base64,
                    filename: file.name,
                    recordId: this.fileUploadRecordId || null
                });
                this.attachedFiles = [
                    ...this.attachedFiles,
                    { documentId: contentDocumentId, name: file.name }
                ];
            }
        } catch (err) {
            const msg = err?.body?.message
                || err?.body?.fieldErrors?.ShareType?.[0]?.message
                || err?.body?.output?.errors?.[0]?.message
                || err?.message
                || 'שגיאה לא ידועה';
            this.showToast('שגיאה בהעלאה', msg, 'error');
        } finally {
            this.isUploadingDrop = false;
        }
    }

    readFileAsBase64(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => resolve(reader.result.split(',')[1]);
            reader.onerror = () => reject(new Error('קריאת הקובץ נכשלה'));
            reader.readAsDataURL(file);
        });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    getErrorMessage(error) {
        console.error('Full error object:', JSON.stringify(error));
        if (error?.body?.message) return error.body.message;
        if (error?.body?.fieldErrors)
            return JSON.stringify(error.body.fieldErrors);
        if (error?.body?.pageErrors)
            return error.body.pageErrors.map((e) => e.message).join(', ');
        if (error?.message) return error.message;
        return 'An unexpected error occurred. Check browser console for details.';
    }

    stripHtmlContent(html) {
        if (!html) return '';
        return html
            .replace(/<[^>]*>/g, '')
            .replace(/&nbsp;/g, ' ')
            .trim();
    }

    // ============ Link to Record Methods ============

    handleLinkClick(event) {
        event.stopPropagation();
        const emailId = event.currentTarget.dataset.id;
        this.linkEmailId = emailId;
        this.resetLinkModal();
        this.showLinkModal = true;
        this.loadExistingLinks(emailId);
    }

    async loadExistingLinks(emailId) {
        this.isLoadingLinks = true;
        try {
            const links = await getEmailLinkedRecords({
                emailCorrespondenceId: emailId
            });
            this.existingLinks = links.map((link) => ({
                ...link,
                recordUrl: '/' + link.recordId
            }));
            this.emailLinkedRecordsMap.set(emailId, links);
            this.emails = this.emails.map((email) => this.processEmail(email));
        } catch (error) {
            console.error('Error loading existing links:', error);
            this.existingLinks = [];
        } finally {
            this.isLoadingLinks = false;
        }
    }

    resetLinkModal() {
        this.linkObjectType = '';
        this.linkSearchTerm = '';
        this.linkSearchResults = [];
        this.selectedLinkRecord = null;
        this.selectedOfferIds = [];
        this.isLinking = false;
        this.isSearching = false;
        this.existingLinks = [];
        this.isLoadingLinks = false;
        this.linkNotesText = '';
        this.showInlineCreate = false;
        this.inlineRecordTypeId = '';
        this.inlineRecordTypeOptions = [];
        this.showAllInlineFields = false;
    }

    handleLinkObjectTypeChange(event) {
        this.linkObjectType = event.detail.value;
        this.linkSearchResults = [];
        this.selectedLinkRecord = null;
        this.selectedOfferIds = [];
        this.linkNotesText = '';
        this.showInlineCreate = false;
        this.inlineRecordTypeId = '';
        this.showAllInlineFields = false;

        if (this.linkSearchTerm && this.linkSearchTerm.length >= 2) {
            this.performLinkSearch();
        }
    }

    handleLinkSearchTermChange(event) {
        this.linkSearchTerm = event.detail.value;
        this.selectedLinkRecord = null;
        this.selectedOfferIds = [];

        clearTimeout(this.searchTimeout);
        if (
            this.linkSearchTerm &&
            this.linkSearchTerm.length >= 2 &&
            this.linkObjectType
        ) {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            this.searchTimeout = setTimeout(() => {
                this.performLinkSearch();
            }, 300);
        } else {
            this.linkSearchResults = [];
        }
    }

    async performLinkSearch() {
        if (
            !this.linkObjectType ||
            !this.linkSearchTerm ||
            this.linkSearchTerm.length < 2
        ) {
            return;
        }

        this.isSearching = true;

        try {
            const results = await searchRecordsForLinking({
                searchTerm: this.linkSearchTerm,
                objectType: this.linkObjectType
            });

            const baseStyle =
                'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
            const normalStyle = baseStyle + ' background: white;';

            this.linkSearchResults = results.map((r) => ({
                ...r,
                isSelected: false,
                rowStyle: normalStyle
            }));
        } catch (error) {
            console.error('Search error:', error);
            this.showToast('שגיאה', 'חיפוש הרשומות נכשל', 'error');
        } finally {
            this.isSearching = false;
        }
    }

    handleSelectLinkRecord(event) {
        const recordId = event.currentTarget.dataset.id;

        const baseStyle =
            'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
        const normalStyle = baseStyle + ' background: white;';
        const selectedStyle =
            baseStyle +
            ' background: #dbeafe; border-right: 3px solid #3b82f6;';

        // Offer linking is multi-select: toggle the clicked row in/out
        // of selectedOfferIds. Every other object type keeps the
        // existing single-select semantics.
        if (this.isOfferLink) {
            const current = new Set(this.selectedOfferIds);
            if (current.has(recordId)) {
                current.delete(recordId);
            } else {
                current.add(recordId);
            }
            this.selectedOfferIds = Array.from(current);
            this.linkSearchResults = this.linkSearchResults.map((r) => ({
                ...r,
                isSelected: current.has(r.recordId),
                rowStyle: current.has(r.recordId) ? selectedStyle : normalStyle
            }));
            // selectedLinkRecord still points at the most-recently
            // toggled-on row, so the optional notes block keeps a
            // sensible context. Clear when the user toggles everything
            // off.
            this.selectedLinkRecord = current.size
                ? this.linkSearchResults.find((r) => current.has(r.recordId))
                : null;
            return;
        }

        this.selectedLinkRecord = this.linkSearchResults.find(
            (r) => r.recordId === recordId
        );
        this.linkSearchResults = this.linkSearchResults.map((r) => ({
            ...r,
            isSelected: r.recordId === recordId,
            rowStyle: r.recordId === recordId ? selectedStyle : normalStyle
        }));
    }

    async handleConfirmLink() {
        if (!this.linkEmailId) {
            this.showToast('שגיאה', 'נא לבחור רשומה לקישור', 'error');
            return;
        }

        // Offer linking routes through linkEmailToMultipleOffers so any
        // number of selected offers gets attached in a single trip via
        // the junction. linkNotesText is intentionally not threaded
        // through the multi-link API for now — notes apply per single
        // offer; if the user picked multiple offers, save without notes
        // so we don't silently apply the same note to all of them.
        if (this.isOfferLink) {
            const offerIds = (this.selectedOfferIds || []).slice();
            if (!offerIds.length) {
                this.showToast(
                    'שגיאה',
                    'נא לבחור לפחות הצעה אחת לקישור',
                    'error'
                );
                return;
            }
            this.isLinking = true;
            try {
                const hasNotes =
                    offerIds.length === 1 &&
                    this.linkNotesText !== null &&
                    this.linkNotesText !== undefined &&
                    this.linkNotesText !== '';
                if (hasNotes) {
                    await linkEmailToRecordWithNotes({
                        emailCorrespondenceId: this.linkEmailId,
                        targetRecordId: offerIds[0],
                        objectType: this.linkObjectType,
                        notesText: this.linkNotesText
                    });
                } else {
                    await linkEmailToMultipleOffers({
                        emailCorrespondenceId: this.linkEmailId,
                        offerIds: offerIds
                    });
                }
                this.showToast(
                    'הצלחה',
                    offerIds.length > 1
                        ? `קושרו ${offerIds.length} הצעות`
                        : 'האימייל קושר בהצלחה',
                    'success'
                );
                this.handleCloseLinkModal();
                this.loadEmails();
            } catch (error) {
                console.error('Link error:', error);
                this.showToast('שגיאה', this.getErrorMessage(error), 'error');
            } finally {
                this.isLinking = false;
            }
            return;
        }

        if (!this.selectedLinkRecord) {
            this.showToast('שגיאה', 'נא לבחור רשומה לקישור', 'error');
            return;
        }

        this.isLinking = true;
        try {
            await linkEmailToRecord({
                emailCorrespondenceId: this.linkEmailId,
                targetRecordId: this.selectedLinkRecord.recordId,
                objectType: this.linkObjectType
            });
            this.showToast('הצלחה', `האימייל קושר בהצלחה`, 'success');
            this.handleCloseLinkModal();
            this.loadEmails();
        } catch (error) {
            console.error('Link error:', error);
            this.showToast('שגיאה', this.getErrorMessage(error), 'error');
        } finally {
            this.isLinking = false;
        }
    }

    async handleUnlinkRecord(event) {
        event.preventDefault();
        event.stopPropagation();

        const objectType = event.currentTarget.dataset.objecttype;

        if (!this.linkEmailId || !objectType) {
            return;
        }

        this.isLinking = true;

        try {
            await unlinkEmailFromRecord({
                emailCorrespondenceId: this.linkEmailId,
                objectType: objectType
            });

            this.showToast('הצלחה', 'הקישור הוסר בהצלחה', 'success');

            // Refresh existing links
            await this.loadExistingLinks(this.linkEmailId);

            // Refresh email list
            this.loadEmails();
        } catch (error) {
            console.error('Unlink error:', error);
            this.showToast('שגיאה', this.getErrorMessage(error), 'error');
        } finally {
            this.isLinking = false;
        }
    }

    handleCloseLinkModal() {
        this.showLinkModal = false;
        this.resetLinkModal();
        this.linkEmailId = null;
    }

    // ============ Create Task Modal Methods ============

    get taskButtonDisabled() {
        return this.isCreatingTask || !this.taskAssignedTo;
    }

    get taskButtonLabel() {
        return this.isCreatingTask ? 'יוצר...' : 'צור משימה';
    }

    async handleCreateTaskClick(event) {
        event.stopPropagation();
        const emailId = event.currentTarget.dataset.id;
        this.taskEmailId = emailId;
        this.showTaskModal = true;

        if (this.userOptions.length === 0) {
            await this.loadUsers();
        }
    }

    async loadUsers() {
        this.isLoadingUsers = true;
        try {
            const users = await getUsers();
            this.userOptions = users.map((user) => ({
                label: user.Name,
                value: user.Id
            }));
        } catch (error) {
            console.error('Error loading users:', error);
            this.showToast('שגיאה', 'טעינת המשתמשים נכשלה', 'error');
        } finally {
            this.isLoadingUsers = false;
        }
    }

    handleTaskAssignedToChange(event) {
        this.taskAssignedTo = event.detail.value;
    }

    async handleConfirmCreateTask() {
        if (!this.taskAssignedTo) {
            this.showToast('שגיאה', 'נא לבחור משתמש להקצאת המשימה.', 'error');
            return;
        }

        this.isCreatingTask = true;

        try {
            const taskId = await createTaskFromEmail({
                emailCorrespondenceId: this.taskEmailId,
                assignedToUserId: this.taskAssignedTo
            });

            this.showToast('הצלחה', 'המשימה נוצרה בהצלחה', 'success');
            this.handleCloseTaskModal();

            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: taskId,
                    objectApiName: 'Task',
                    actionName: 'view'
                }
            });

            this.loadEmails();
        } catch (error) {
            console.error('Create task error:', error);
            this.showToast('שגיאה', this.getErrorMessage(error), 'error');
        } finally {
            this.isCreatingTask = false;
        }
    }

    handleCloseTaskModal() {
        this.showTaskModal = false;
        this.taskAssignedTo = '';
        this.taskEmailId = null;
    }

    // ============ Dismiss Email Methods (Without Refresh) ============

    async handleDismissClick(event) {
        event.stopPropagation();
        const emailId = event.currentTarget.dataset.id;

        if (!this.fromAddressFilter || !this.fromAddressFilter.trim()) {
            this.showToast(
                'שגיאה',
                'התיבה לא הוגדרה — לא ניתן לסגור ללא כתובת תיבה',
                'error'
            );
            return;
        }

        this.isDismissing = true;

        try {
            await dismissEmail({
                emailCorrespondenceId: emailId,
                mailboxAddresses: this.fromAddressFilter
            });

            // Remove from local array WITHOUT re-fetching (dismiss without refresh)
            this.emails = this.emails.filter((email) => email.id !== emailId);

            // If the dismissed email was expanded, clear expanded state
            if (this.expandedEmailId === emailId) {
                this.expandedEmailId = null;
            }

            this.showToast('הצלחה', 'האימייל הוסר מהרשימה', 'success');
        } catch (error) {
            console.error('Dismiss error:', error);
            this.showToast('שגיאה', this.getErrorMessage(error), 'error');
        } finally {
            this.isDismissing = false;
        }
    }

    get flagButtonLabel() {
        return this.selectedEmailRecord && this.selectedEmailRecord.isFlagged
            ? 'הסר דגל'
            : 'סמן כדחוף';
    }

    get flagButtonVariant() {
        return this.selectedEmailRecord && this.selectedEmailRecord.isFlagged
            ? 'destructive-text'
            : 'neutral';
    }

    async handleToggleFlag(event) {
        event.stopPropagation();
        const emailId = event.currentTarget.dataset.id || this.expandedEmailId;
        try {
            const newFlagged = await toggleEmailFlag({
                emailCorrespondenceId: emailId
            });
            this.emails = this.emails.map((e) => {
                return e.id === emailId ? { ...e, isFlagged: newFlagged } : e;
            });
            this.showToast(
                'הצלחה',
                newFlagged ? 'המייל סומן כדחוף' : 'הדגל הוסר',
                'success'
            );
        } catch (error) {
            this.showToast('שגיאה', 'לא ניתן לעדכן את הדגל', 'error');
        }
    }
}