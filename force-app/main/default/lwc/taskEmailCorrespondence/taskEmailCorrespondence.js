import { LightningElement, api, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';

import getEmailsForTask from '@salesforce/apex/SendEmailController.getEmailsForTask';
import getEmailsForRecord from '@salesforce/apex/SendEmailController.getEmailsForRecord';
import saveEmailNote from '@salesforce/apex/SendEmailController.saveEmailNote';
import getAvailableFromAddresses from '@salesforce/apex/SendEmailController.getAvailableFromAddresses';
import sendEmail from '@salesforce/apex/SendEmailController.sendEmail';
import linkEmailToRecord from '@salesforce/apex/SendEmailController.linkEmailToRecord';
import linkEmailToMultipleOffers from '@salesforce/apex/SendEmailController.linkEmailToMultipleOffers';
import unlinkEmailFromRecord from '@salesforce/apex/SendEmailController.unlinkEmailFromRecord';
import searchRecordsForLinking from '@salesforce/apex/SendEmailController.searchRecordsForLinking';
import getEmailLinkedRecords from '@salesforce/apex/SendEmailController.getEmailLinkedRecords';
import getRelatedFiles from '@salesforce/apex/SendEmailController.getRelatedFiles';
import getRelatedContacts from '@salesforce/apex/SendEmailController.getRelatedContacts';
import searchAllContacts from '@salesforce/apex/SendEmailController.searchAllContacts';
import getEmailTemplates from '@salesforce/apex/SendEmailController.getEmailTemplates';
import mergeEmailTemplate from '@salesforce/apex/SendEmailController.mergeEmailTemplate';
import getLastUsedTemplateId from '@salesforce/apex/SendEmailController.getLastUsedTemplateId';
import setLastUsedTemplateId from '@salesforce/apex/SendEmailController.setLastUsedTemplateId';
import markEmailOpened from '@salesforce/apex/SendEmailController.markEmailOpened';
import toggleEmailFlag from '@salesforce/apex/SendEmailController.toggleEmailFlag';
import USER_ID from '@salesforce/user/Id';
import USER_NAME_FIELD from '@salesforce/schema/User.Name';
import getFileSizes from '@salesforce/apex/SendEmailController.getFileSizes';
import getFilesByIds from '@salesforce/apex/SendEmailController.getFilesByIds';

import TASK_WHAT_ID from '@salesforce/schema/Task.WhatId';
import TASK_WHO_ID from '@salesforce/schema/Task.WhoId';

const MAX_FILE_SIZE = 25000000; // 25 MB in bytes

export default class TaskEmailCorrespondence extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    @api objectApiName;

    @track emails = [];
    @track isLoading = true;
    @track expandedEmailId = null;
    @track isCollapsed = false;
    @track searchTerm = '';

    // Cache the current user's display name so we can paint the "first
    // opener" badge optimistically when the user expands an unread email,
    // without round-tripping back to the server for it.
    currentUserName = '';
    @wire(getRecord, { recordId: USER_ID, fields: [USER_NAME_FIELD] })
    wiredUser({ data }) {
        if (data) {
            this.currentUserName = getFieldValue(data, USER_NAME_FIELD) || '';
        }
    }

    // Note editor modal (pencil icon next to each row)
    @track noteEditorOpen = false;
    @track noteEditorEmailId = null;
    @track noteDraft = '';
    @track noteSaving = false;

    @track showEmailModal = false;
    @track modalMode = 'reply';
    @track modalToAddress = '';
    @track modalCcAddress = '';
    @track modalBccAddress = '';
    @track modalSubject = '';
    @track modalBody = '';
    @track modalQuotedText = '';
    @track modalFromAddress = '';
    @track modalRecordId = null;
    @track fromAddressOptions = [];
    @track attachedFiles = [];
    @track isSending = false;

    // Link to Record modal
    @track showLinkModal = false;
    @track linkObjectType = '';
    @track linkSearchTerm = '';
    @track linkSearchResults = [];
    @track selectedLinkRecord = null;
    @track isLinking = false;
    @track isSearching = false;
    @track existingLinks = [];
    @track isLoadingLinks = false;
    linkEmailId = null;

    // Related Files Picker
    @track relatedFiles = [];
    @track showFilesPicker = false;
    @track isLoadingFiles = false;
    @track hiddenRelatedFileIds = [];

    // Related Contacts Picker
    @track relatedContacts = [];
    @track showContactsPicker = false;
    @track isLoadingContacts = false;

    // Global Contact Search (To / CC / BCC)
    @track showToContactSearch = false;
    @track showCcContactSearch = false;
    @track showBccContactSearch = false;
    @track contactSearchTerm = '';
    @track contactSearchResults = [];
    @track isSearchingContacts = false;
    contactSearchTimeout;

    // Email Templates
    @track emailTemplates = [];
    @track selectedTemplateId = '';
    @track isLoadingTemplates = false;
    @track isMergingTemplate = false;

    // Store linked records for each email
    emailLinkedRecordsMap = new Map();

    fromAddressMap = new Map();
    selectedEmail = null;
    wiredTaskResult;

    @wire(getRecord, {
        recordId: '$recordId',
        fields: [TASK_WHAT_ID, TASK_WHO_ID]
    })
    wiredTask(result) {
        this.wiredTaskResult = result;
        if (result.data) {
            this.loadEmails();
        } else if (result.error) {
            console.error('Error loading task:', result.error);
            this.loadEmails();
        }
    }

    connectedCallback() {
        if (this.objectApiName && this.objectApiName !== 'Task') {
            this.loadEmails();
        }
        // Load templates once on connect
        this.loadTemplates();
    }

    async loadEmails() {
        this.isLoading = true;
        try {
            let data;
            if (this.objectApiName === 'Task') {
                data = await getEmailsForTask({ taskId: this.recordId });
            } else {
                data = await getEmailsForRecord({
                    recordId: this.recordId,
                    objectType: this.objectApiName
                });
            }

            // Fetch linked records for each email
            await this.fetchLinkedRecordsForEmails(data);

            this.emails = data.map((email) => this.processEmail(email));
        } catch (error) {
            console.error('Error loading emails:', error);
        } finally {
            this.isLoading = false;
        }
    }

    async fetchLinkedRecordsForEmails(emails) {
        this.emailLinkedRecordsMap.clear();

        // Fetch linked records for each email in parallel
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

    get cardTitle() {
        const count = this.emails ? this.emails.length : 0;
        return `התכתבות אימייל (${count})`;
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

    get hasEmails() {
        return this.emails && this.emails.length > 0;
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

    get modalTitle() {
        return this.modalMode === 'reply' ? '↩️ השב' : '↪️ העבר אימייל';
    }

    get isReplyMode() {
        return this.modalMode === 'reply';
    }

    get hasQuotedText() {
        return this.modalMode === 'reply' && this.modalQuotedText;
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
        return this.modalMode === 'reply' ? 'שלח תשובה' : 'העבר';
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
        return this.isLinking || !this.selectedLinkRecord;
    }

    get linkButtonLabel() {
        return this.isLinking ? 'מקשר...' : 'קשר אימייל';
    }

    get hasExistingLinks() {
        return this.existingLinks && this.existingLinks.length > 0;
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

    // Related Contacts Picker getters
    get hasRelatedContacts() {
        return this.relatedContacts && this.relatedContacts.length > 0;
    }

    get hasContactSearchResults() {
        return (
            this.contactSearchResults && this.contactSearchResults.length > 0
        );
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
        if (this.emailTemplates.length > 0) return; // Already loaded

        this.isLoadingTemplates = true;
        try {
            this.emailTemplates = await getEmailTemplates();
        } catch (error) {
            console.error('Error loading templates:', error);
        } finally {
            this.isLoadingTemplates = false;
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
        const opts = options || { showSuccessToast: true, persist: true };
        this.isMergingTemplate = true;
        try {
            const result = await mergeEmailTemplate({
                templateId: templateId,
                recordId: this.modalRecordId
            });

            // Only replace subject when not forwarding (preserve "Fwd: ..." subject).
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
                    // Prepend the template above the forwarded message body.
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

    // Auto-apply the user's last-used template when a reply/forward modal opens.
    async autoApplyLastUsedTemplate() {
        if (this.selectedTemplateId) return;
        if (!this.emailTemplates || this.emailTemplates.length === 0) return;

        try {
            const lastTemplateId = await getLastUsedTemplateId();
            if (
                !lastTemplateId ||
                !this.emailTemplates.some((t) => t.id === lastTemplateId)
            ) {
                return;
            }
            this.selectedTemplateId = lastTemplateId;
            await this.applyTemplate(lastTemplateId, {
                showSuccessToast: false,
                persist: false
            });
        } catch (error) {
            console.warn('Could not auto-apply last-used template:', error);
        }
    }

    processEmail(email) {
        const isExpanded = this.expandedEmailId === email.id;
        const isInbound = email.direction === 'Inbound';
        const isUnread = !email.isRead;

        // Row style. Unread rows get a heavier left border + slightly more
        // saturated background so the eye lands on them first when scanning
        // a busy thread. Read rows fall back to the existing soft tinted
        // backgrounds so the layout stays calm.
        const baseRowStyle =
            'display: flex; align-items: flex-start; padding: 0.85rem 1rem; cursor: pointer; gap: 0.85rem; transition: background 0.15s; border-bottom: 1px solid #e2e8f0;' +
            (isUnread
                ? ' border-right: 4px solid ' +
                  (isInbound ? '#22c55e' : '#3b82f6') +
                  ';'
                : '');
        const inboundBg =
            'background: linear-gradient(135deg, #f0fdf4 0%, #dcfce7 100%);';
        const outboundBg =
            'background: linear-gradient(135deg, #f0f9ff 0%, #e0f2fe 100%);';

        // Icon container style
        const iconBaseStyle =
            'width: 36px; height: 36px; border-radius: 50%; display: flex; align-items: center; justify-content: center;';
        const inboundIconStyle =
            iconBaseStyle +
            ' background: linear-gradient(135deg, #dcfce7 0%, #bbf7d0 100%); border: 2px solid #22c55e;';
        const outboundIconStyle =
            iconBaseStyle +
            ' background: linear-gradient(135deg, #dbeafe 0%, #bfdbfe 100%); border: 2px solid #3b82f6;';

        // Direction badge style
        const badgeBaseStyle =
            'font-size: 0.65rem; font-weight: 700; padding: 0.2rem 0.5rem; border-radius: 4px; text-transform: uppercase;';
        const inboundBadgeStyle =
            badgeBaseStyle +
            ' background: linear-gradient(135deg, #dcfce7 0%, #bbf7d0 100%); color: #15803d; border: 1px solid #86efac;';
        const outboundBadgeStyle =
            badgeBaseStyle +
            ' background: linear-gradient(135deg, #dbeafe 0%, #bfdbfe 100%); color: #1e40af; border: 1px solid #93c5fd;';

        // Expanded container style
        const expandedBaseStyle =
            'border-radius: 12px 0 0 12px; overflow: hidden; margin: 0 3rem 1rem 1rem;';
        const inboundExpandedStyle =
            expandedBaseStyle +
            ' background: linear-gradient(180deg, #f0fdf4 0%, #dcfce7 100%); border-right: 4px solid #22c55e;';
        const outboundExpandedStyle =
            expandedBaseStyle +
            ' background: linear-gradient(180deg, #eff6ff 0%, #dbeafe 100%); border-right: 4px solid #3b82f6;';

        // Get linked records for this email and filter out the current record context
        const allLinks = this.emailLinkedRecordsMap.get(email.id) || [];
        const otherLinks = allLinks
            .filter((link) => {
                // Exclude the current record we're viewing
                return link.recordId !== this.recordId;
            })
            .map((link) => ({
                ...link,
                recordUrl: '/' + link.recordId,
                badgeStyle: this.getBadgeStyleForObjectType(link.objectType),
                linkKey: link.recordId + '_link',
                separatorKey: link.recordId + '_sep'
            }));

        return {
            ...email,
            isExpanded,
            isInbound,
            directionIcon: isInbound ? 'utility:email' : 'utility:send',
            directionLabel: isInbound ? 'נכנס' : 'יוצא',
            displayName: isInbound
                ? email.fromName || email.fromAddress || 'Unknown'
                : email.toAddress || 'Unknown',
            formattedDate: this.formatDate(email.emailDate),
            formattedTime: this.formatTime(email.emailDate),
            formattedDateTime: this.formatDateTime(email.emailDate),
            expandIcon: isExpanded
                ? 'utility:chevrondown'
                : 'utility:chevronright',
            rowStyle: baseRowStyle + (isInbound ? inboundBg : outboundBg),
            iconContainerStyle: isInbound
                ? inboundIconStyle
                : outboundIconStyle,
            directionBadgeStyle: isInbound
                ? inboundBadgeStyle
                : outboundBadgeStyle,
            expandedContainerStyle: isInbound
                ? inboundExpandedStyle
                : outboundExpandedStyle,
            emailRecordUrl: '/' + email.id,
            relatedRecordUrl: email.relatedRecordId
                ? '/' + email.relatedRecordId
                : null,
            // CC Address display
            hasCcAddress: email.ccAddress != null && email.ccAddress !== '',
            // BCC Address display
            hasBccAddress: email.bccAddress != null && email.bccAddress !== '',
            // טיפול שוטף doesn't care who *read* the email — it cares
            // who *handled it* (clicked "הסר מהרשימה" on the home inbox).
            // Show that attribution only after the email has been dismissed;
            // when it's still pending we render nothing to reduce noise.
            readBadgeText: email.isDismissed
                ? this.formatDismissedLabel(
                      email.dismissedByName,
                      email.dismissedDate
                  )
                : '',
            readBadgeStyle: email.isDismissed
                ? 'font-size: 0.7rem; padding: 0.15rem 0.5rem; border-radius: 9999px; background: #ecfdf5; color: #047857; border: 1px solid #6ee7b7;'
                : '',
            // Attachment indicator — paperclip chip shows the count when
            // > 1, just the icon when exactly 1. attachmentTitle is the
            // hover tooltip ("1 קובץ מצורף" / "3 קבצים מצורפים").
            hasMultipleAttachments:
                typeof email.attachmentCount === 'number' &&
                email.attachmentCount > 1,
            attachmentTitle:
                typeof email.attachmentCount === 'number' &&
                email.attachmentCount > 0
                    ? email.attachmentCount === 1
                        ? 'קובץ מצורף'
                        : `${email.attachmentCount} קבצים מצורפים`
                    : 'קובץ מצורף',
            // Inline note (pencil icon). hasNote drives the chip preview,
            // notePreview is a single-line truncation for that chip,
            // noteButtonTitle is the tooltip on the pencil button.
            hasNote: email.note && email.note.trim().length > 0,
            notePreview: email.note
                ? email.note.split(/\r?\n/)[0].slice(0, 60)
                : '',
            noteButtonTitle:
                email.note && email.note.trim().length > 0
                    ? 'ערוך הערה'
                    : 'הוסף הערה',
            // Other linked records (excluding current context)
            otherLinkedRecords: otherLinks,
            hasOtherLinks: otherLinks.length > 0,
            // Flag (דגל) — marks the email as urgent, like Outlook flag.
            isFlagged: email.isFlagged === true,
            flagIconName:
                email.isFlagged === true
                    ? 'utility:priority'
                    : 'utility:priority',
            flagIconStyle:
                email.isFlagged === true
                    ? 'color: #dc2626;'
                    : 'color: #94a3b8;',
            flagTitle: email.isFlagged === true ? 'הסר דגל' : 'סמן כדחוף'
        };
    }

    getBadgeStyleForObjectType(objectType) {
        switch (objectType) {
            case 'Contact':
                return 'background-color: #e0f2fe; color: #0369a1;';
            case 'ProFin__Life_Application__c':
                return 'background-color: #dcfce7; color: #166534;';
            case 'ProFin__Claim__c':
                return 'background-color: #fef3c7; color: #92400e;';
            case 'ProFin__Policy_Operation__c':
                return 'background-color: #f3e8ff; color: #7c3aed;';
            case 'Account':
                return 'background-color: #fee2e2; color: #991b1b;';
            default:
                return 'background-color: #f3f4f6; color: #374151;';
        }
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

    // Sibling to formatDate — gives "HH:mm" so the row can show date and
    // time stacked, matching the home-page email row layout.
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

    formatFirstOpenedLabel(userName, dateValue) {
        // "נקרא ע״י <user> · <date>" — kept short so it fits next to the
        // direction badge without wrapping. Falls back gracefully if the
        // user name (or even the date) is missing — we never want this
        // helper to throw and break the row render.
        const who = userName ? `נקרא ע״י ${userName}` : 'נקרא';
        if (!dateValue) return who;
        const d = new Date(dateValue);
        const when = d.toLocaleDateString('he-IL', {
            month: 'short',
            day: 'numeric',
            hour: 'numeric',
            minute: '2-digit'
        });
        return `${who} · ${when}`;
    }

    formatDismissedLabel(userName, dateValue) {
        // "הוסר ע״י <user> · <date>" — populated when the user clicks
        // "הסר מהרשימה" on the home inbox. Mirrors formatFirstOpenedLabel.
        const who = userName ? `הוסר ע״י ${userName}` : 'הוסר';
        if (!dateValue) return who;
        const d = new Date(dateValue);
        const when = d.toLocaleDateString('he-IL', {
            month: 'short',
            day: 'numeric',
            hour: 'numeric',
            minute: '2-digit'
        });
        return `${who} · ${when}`;
    }

    // Note editor — open/close + save handlers wired to the pencil icon
    // next to each email row.
    async handleToggleFlag(event) {
        event.stopPropagation();
        const emailId = event.currentTarget.dataset.id;
        try {
            const newFlagged = await toggleEmailFlag({
                emailCorrespondenceId: emailId
            });
            this.emails = this.emails.map((e) => {
                return e.id === emailId ? { ...e, isFlagged: newFlagged } : e;
            });
        } catch (e) {
            this.showToast('שגיאה', 'לא ניתן לעדכן את הדגל', 'error');
        }
    }

    handleOpenNoteEditor(event) {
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
            // Update the local copy so the chip refreshes without a full
            // wire refetch.
            const savedId = this.noteEditorEmailId;
            const newNote = this.noteDraft || '';
            this.emails = (this.emails || []).map((e) => {
                return e.id === savedId
                    ? {
                          ...e,
                          note: newNote,
                          hasNote: newNote && newNote.trim().length > 0,
                          notePreview: newNote
                              ? newNote.split(/\r?\n/)[0].slice(0, 60)
                              : '',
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

    handleRefresh() {
        this.loadEmails();
        if (this.wiredTaskResult) {
            refreshApex(this.wiredTaskResult);
        }
    }

    handleToggleExpand(event) {
        const emailId = event.currentTarget.dataset.id;
        const wasCollapsed = this.expandedEmailId !== emailId;
        this.expandedEmailId =
            this.expandedEmailId === emailId ? null : emailId;
        this.emails = this.emails.map((email) => this.processEmail(email));

        // First-open tracking: if the user just expanded the row AND nobody
        // has opened this email before, stamp First_Opened_Date / By on the
        // server. The Apex method is idempotent — if there's already a first
        // opener it's a no-op so we don't overwrite the original reader.
        if (wasCollapsed) {
            const email = this.emails.find((e) => e.id === emailId);
            if (email && !email.isRead) {
                markEmailOpened({ emailCorrespondenceId: emailId })
                    .then(() => {
                        // Reflect the new read state without a full reload —
                        // we know who opened it and when.
                        this.emails = this.emails.map((e) => {
                            if (e.id !== emailId) {
                                return e;
                            }
                            return this.processEmail({
                                ...e,
                                isRead: true,
                                firstOpenedDate: new Date().toISOString(),
                                firstOpenedByName: this.currentUserName
                            });
                        });
                    })
                    .catch((err) => {
                        // Best-effort: don't block the user on a tracking
                        // failure, but log it so we notice if the field is
                        // unreachable (e.g. FLS misconfiguration).
                        console.error('markEmailOpened failed:', err);
                    });
            }
        }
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

    handleStopPropagation(event) {
        event.stopPropagation();
    }

    handleRecordClick(event) {
        event.stopPropagation();
    }

    handleViewRecord(event) {
        event.stopPropagation();
        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.id === emailId);

        if (email && email.id) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: email.id,
                    objectApiName: 'ProFin__Email_Correspondence__c',
                    actionName: 'view'
                }
            });
        }
    }

    async handleReply(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.id === emailId);
        if (!email) return;

        this.selectedEmail = email;
        this.modalMode = 'reply';
        this.resetModalFields();

        this.modalToAddress = email.fromAddress || '';
        this.modalRecordId = email.relatedRecordId || this.recordId;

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

        this.showEmailModal = true;
        this.autoApplyLastUsedTemplate();
    }

    async handleReplyAll(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.id === emailId);
        if (!email) return;

        this.selectedEmail = email;
        this.modalMode = 'replyAll';
        this.resetModalFields();

        this.modalToAddress = email.fromAddress || '';
        this.modalCcAddress = this.buildReplyAllCc(email);
        this.modalRecordId = email.relatedRecordId || this.recordId;

        let cleanSubject = this.stripPrefixesFromSubject(email.subject || '');
        this.modalSubject = 'Re: ' + cleanSubject;

        this.modalQuotedText = this.buildQuotedText(email);

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        await this.loadRelatedFilesAndContacts();

        this.showEmailModal = true;
        this.autoApplyLastUsedTemplate();
    }

    buildReplyAllCc(email) {
        const allRecipients = new Set();

        if (email.toAddress) {
            email.toAddress.split(/[,;]/).forEach((addr) => {
                const trimmed = addr.trim().toLowerCase();
                if (trimmed) allRecipients.add(trimmed);
            });
        }

        if (email.ccAddress) {
            email.ccAddress.split(/[,;]/).forEach((addr) => {
                const trimmed = addr.trim().toLowerCase();
                if (trimmed) allRecipients.add(trimmed);
            });
        }

        if (email.fromAddress) {
            allRecipients.delete(email.fromAddress.toLowerCase());
        }

        return Array.from(allRecipients).join(', ');
    }

    async handleForward(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.id === emailId);
        if (!email) return;

        this.selectedEmail = email;
        this.modalMode = 'forward';
        this.resetModalFields();

        this.modalToAddress = '';
        this.modalRecordId = email.relatedRecordId || this.recordId;

        let cleanSubject = this.stripPrefixesFromSubject(email.subject || '');
        this.modalSubject = 'Fwd: ' + cleanSubject;

        this.modalBody = this.buildForwardedText(email);

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        // Load related files and contacts for the modal
        await this.loadRelatedFilesAndContacts();

        // Auto-attach the original email's attachments when forwarding
        if (email.attachmentIds && email.attachmentIds.length > 0) {
            try {
                const files = await getFilesByIds({
                    contentDocumentIds: email.attachmentIds
                });
                this.attachedFiles = files.map((f) => ({
                    documentId: f.contentDocumentId,
                    name: f.fullName
                }));
            } catch (err) {
                console.error('Error loading forward attachments:', err);
            }
        }

        this.showEmailModal = true;
        this.autoApplyLastUsedTemplate();
    }

    // Load related files and contacts for the reply/forward modal
    async loadRelatedFilesAndContacts() {
        const recordIdToUse = this.modalRecordId || this.recordId;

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
            this.showBccContactSearch = false;
        }
    }

    // Toggle Related Contacts Picker
    handleToggleContactsPicker() {
        this.showContactsPicker = !this.showContactsPicker;
        if (this.showContactsPicker) {
            this.showFilesPicker = false;
            this.showToContactSearch = false;
            this.showCcContactSearch = false;
            this.showBccContactSearch = false;
        }
    }

    // ============ Global Contact Search ============

    handleToggleToContactSearch() {
        this.showToContactSearch = !this.showToContactSearch;
        if (this.showToContactSearch) {
            this.showCcContactSearch = false;
            this.showBccContactSearch = false;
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
            this.showBccContactSearch = false;
            this.showFilesPicker = false;
            this.showContactsPicker = false;
            this.contactSearchTerm = '';
            this.contactSearchResults = [];
        }
    }

    handleToggleBccContactSearch() {
        this.showBccContactSearch = !this.showBccContactSearch;
        if (this.showBccContactSearch) {
            this.showToContactSearch = false;
            this.showCcContactSearch = false;
            this.showFilesPicker = false;
            this.showContactsPicker = false;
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

    handleSelectContactForBcc(event) {
        const contactId = event.currentTarget.dataset.id;
        const contact = this.contactSearchResults.find(
            (c) => c.contactId === contactId
        );

        if (contact && contact.email) {
            let currentBcc = this.modalBccAddress || '';
            if (currentBcc.trim() !== '') {
                if (
                    !currentBcc
                        .toLowerCase()
                        .includes(contact.email.toLowerCase())
                ) {
                    currentBcc += ', ' + contact.email;
                } else {
                    this.showToast(
                        'מידע',
                        'כתובת זו כבר קיימת בהעתק מוסתר',
                        'info'
                    );
                    return;
                }
            } else {
                currentBcc = contact.email;
            }
            this.modalBccAddress = currentBcc;
            this.showToast(
                'הצלחה',
                `${contact.name} נוסף להעתק מוסתר`,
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
        const dateStr = this.formatQuotedDateTime(email.emailDate);
        const senderName = email.fromName || email.fromAddress || 'Unknown';
        let quotedBody = email.body || '';
        if (quotedBody.length > 10000) {
            quotedBody =
                quotedBody.substring(0, 10000) +
                '\n\n[...content truncated...]';
        }
        return `On ${dateStr}, ${senderName} wrote:\n\n${quotedBody}`;
    }

    buildForwardedText(email) {
        // Forward goes into modalBody (not modalQuotedText) and the email
        // is sent as isHtml=true, so the previous plain-text version with
        // \n separators rendered as one unreadable line on the recipient
        // side. Return real HTML — line breaks become <br>, the original
        // body is preserved as-is (it's already HTML when stored), and
        // the forward header sits in a styled block so the recipient can
        // see at a glance what's quoted vs. the new message.
        const senderName = email.fromName || email.fromAddress || 'Unknown';
        const senderAddr = email.fromAddress || '';
        const dateStr = this.formatQuotedDateTime(email.emailDate);
        const subject = email.subject || '';
        const originalBody = email.body || '';
        return (
            '<br/><br/>' +
            '<div style="border-right: 2px solid #ccc; padding-right: 10px; color: #555;">' +
            '<div style="font-weight: 600; margin-bottom: 0.5rem;">---------- Forwarded message ----------</div>' +
            '<div><strong>From:</strong> ' +
            this.escapeHtml(senderName) +
            ' &lt;' +
            this.escapeHtml(senderAddr) +
            '&gt;</div>' +
            '<div><strong>Date:</strong> ' +
            this.escapeHtml(dateStr) +
            '</div>' +
            '<div><strong>Subject:</strong> ' +
            this.escapeHtml(subject) +
            '</div>' +
            '<br/>' +
            originalBody +
            '</div>'
        );
    }

    escapeHtml(s) {
        if (s == null) return '';
        return String(s)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;')
            .replace(/'/g, '&#39;');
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
        this.relatedFiles = [];
        this.hiddenRelatedFileIds = [];
        this.relatedContacts = [];
        // Reset global contact search
        this.showToContactSearch = false;
        this.showCcContactSearch = false;
        this.showBccContactSearch = false;
        this.contactSearchTerm = '';
        this.contactSearchResults = [];
        // Reset template selection
        this.selectedTemplateId = '';
        this.isMergingTemplate = false;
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
    handleModalBodyChange(event) {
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
            this.modalMode === 'reply' &&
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
            if (this.modalMode === 'reply' && this.modalQuotedText) {
                const quotedHtml =
                    '<br/><br/><div style="border-right: 2px solid #ccc; padding-right: 10px; color: #666;">' +
                    this.modalQuotedText.replace(/\n/g, '<br/>') +
                    '</div>';
                fullBody = fullBody + quotedHtml;
            }

            // Forward needs in-reply-to so the new outbound stays in the
            // same thread as the original — without it the forwarded
            // email shows up as a standalone correspondence and the
            // ongoing-handling view loses the conversation continuity.
            const inReplyToId =
                this.modalMode === 'reply' ||
                this.modalMode === 'replyAll' ||
                this.modalMode === 'forward'
                    ? this.selectedEmail?.id || null
                    : null;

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

            const successMsg =
                this.modalMode === 'reply'
                    ? 'התשובה נשלחה בהצלחה'
                    : 'האימייל הועבר בהצלחה';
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

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    getErrorMessage(error) {
        if (error?.body?.message) return error.body.message;
        if (error?.body?.fieldErrors)
            return JSON.stringify(error.body.fieldErrors);
        if (error?.body?.pageErrors)
            return error.body.pageErrors.map((e) => e.message).join(', ');
        if (error?.message) return error.message;
        return 'An unexpected error occurred.';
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
        this.isLinking = false;
        this.isSearching = false;
        this.existingLinks = [];
        this.isLoadingLinks = false;
    }

    handleLinkObjectTypeChange(event) {
        this.linkObjectType = event.detail.value;
        this.linkSearchResults = [];
        this.selectedLinkRecord = null;

        if (this.linkSearchTerm && this.linkSearchTerm.length >= 2) {
            this.performLinkSearch();
        }
    }

    handleLinkSearchTermChange(event) {
        this.linkSearchTerm = event.detail.value;
        this.selectedLinkRecord = null;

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
        this.selectedLinkRecord = this.linkSearchResults.find(
            (r) => r.recordId === recordId
        );

        const baseStyle =
            'padding: 0.75rem 1rem; border-bottom: 1px solid #e5e7eb; cursor: pointer;';
        const normalStyle = baseStyle + ' background: white;';
        const selectedStyle =
            baseStyle +
            ' background: #dbeafe; border-right: 3px solid #3b82f6;';

        this.linkSearchResults = this.linkSearchResults.map((r) => ({
            ...r,
            isSelected: r.recordId === recordId,
            rowStyle: r.recordId === recordId ? selectedStyle : normalStyle
        }));
    }

    async handleConfirmLink() {
        if (!this.selectedLinkRecord || !this.linkEmailId) {
            this.showToast('שגיאה', 'נא לבחור רשומה לקישור', 'error');
            return;
        }

        this.isLinking = true;

        try {
            // Multi-Offer support: when linking another Offer
            // (Life_Application) we route through the junction so the
            // email's primary Application__c isn't overwritten if it's
            // already pointing somewhere else. The Apex method handles
            // the "set primary on first link, junction-only after" logic
            // and is idempotent on re-links.
            if (this.linkObjectType === 'ProFin__Life_Application__c') {
                await linkEmailToMultipleOffers({
                    emailCorrespondenceId: this.linkEmailId,
                    offerIds: [this.selectedLinkRecord.recordId]
                });
            } else {
                await linkEmailToRecord({
                    emailCorrespondenceId: this.linkEmailId,
                    targetRecordId: this.selectedLinkRecord.recordId,
                    objectType: this.linkObjectType
                });
            }

            this.showToast('הצלחה', 'האימייל קושר בהצלחה', 'success');

            // Close the modal after successful linking
            this.handleCloseLinkModal();

            // Refresh email list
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
}