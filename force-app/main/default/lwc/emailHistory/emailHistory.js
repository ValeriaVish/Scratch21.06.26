import { LightningElement, api, track, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import getEmailHistory from '@salesforce/apex/SendEmailController.getEmailHistory';
import uploadBase64File from '@salesforce/apex/SendEmailController.uploadBase64File';
import getEmailDefaults from '@salesforce/apex/SendEmailController.getEmailDefaults';
import getAvailableFromAddresses from '@salesforce/apex/SendEmailController.getAvailableFromAddresses';
import sendEmail from '@salesforce/apex/SendEmailController.sendEmail';
import searchAllContacts from '@salesforce/apex/SendEmailController.searchAllContacts';

const MAX_QUOTED_LENGTH = 10000;

// Hebrew translations
const LABELS = {
    en: {
        emailHistory: 'Email History',
        newEmail: 'New Email',
        from: 'From',
        to: 'To',
        cc: 'CC',
        bcc: 'BCC',
        subject: 'Subject',
        body: 'Body',
        send: 'Send',
        sendReply: 'Send Reply',
        forward: 'Forward',
        sending: 'Sending...',
        cancel: 'Cancel',
        reply: 'Reply',
        forwardEmail: 'Forward Email',
        attachments: 'Attachments',
        sent: 'SENT',
        received: 'RECEIVED',
        noEmails: 'No emails yet',
        hebrewMode: 'עברית',
        englishMode: 'English',
        typeMessage: 'Type your message here...',
        typeReply: 'Type your reply here...'
    },
    he: {
        emailHistory: 'היסטוריית אימיילים',
        newEmail: 'אימייל חדש',
        from: 'מאת',
        to: 'אל',
        cc: 'העתק',
        bcc: 'העתק מוסתר',
        subject: 'נושא',
        body: 'גוף המייל',
        send: 'שליחה',
        sendReply: 'שליחת תשובה',
        forward: 'העבר',
        sending: 'בשליחה...',
        cancel: 'ביטול',
        reply: 'השב',
        forwardEmail: 'העבר אימייל',
        attachments: 'צרופות',
        sent: 'נשלח',
        received: 'התקבל',
        noEmails: 'אין אימיילים עדיין',
        hebrewMode: 'עברית',
        englishMode: 'English',
        typeMessage: '...הקלד את ההודעה כאן',
        typeReply: '...הקלד את התשובה כאן'
    }
};

const STORAGE_KEY = 'profin_email_hebrew_mode';

export default class EmailHistory extends LightningElement {
    @api recordId;
    @api maxEmails = 10;

    @track emails = [];
    @track isLoading = true;
    @track expandedEmailId = null;

    // Modal state
    @track showEmailModal = false;
    @track modalMode = 'new'; // 'new', 'reply', 'forward'
    @track modalToAddress = '';
    @track modalCcAddress = '';
    @track modalBccAddress = '';
    @track modalSubject = '';
    @track modalBody = '';
    @track modalQuotedText = '';
    @track modalFromAddress = '';
    @track fromAddressOptions = [];
    @track attachedFiles = [];
    @track isSending = false;
    @track isDragOver = false;
    @track isUploadingDrop = false;

    // Hebrew mode
    @track isHebrewMode = false;

    // Global Contact Search (To / CC)
    @track showToContactSearch = false;
    @track showCcContactSearch = false;
    @track contactSearchTerm = '';
    @track contactSearchResults = [];
    @track isSearchingContacts = false;
    contactSearchTimeout;

    fromAddressMap = new Map();
    wiredEmailResult;
    currentLimit = 10;
    totalEmails = 0;
    replyToEmailId = null;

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

    get labelEmailHistory() {
        return this.labels.emailHistory;
    }
    get labelNewEmail() {
        return this.labels.newEmail;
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
    get labelCancel() {
        return this.labels.cancel;
    }
    get labelReply() {
        return this.labels.reply;
    }
    get labelForward() {
        return this.labels.forward;
    }
    get labelAttachments() {
        return this.labels.attachments;
    }
    get labelNoEmails() {
        return this.labels.noEmails;
    }

    get toggleLanguageLabel() {
        return this.isHebrewMode
            ? this.labels.englishMode
            : this.labels.hebrewMode;
    }

    get textDirection() {
        return this.isHebrewMode ? 'rtl' : 'ltr';
    }

    get subjectInputStyle() {
        return this.isHebrewMode ? 'direction: rtl; text-align: right;' : '';
    }

    get bodyContainerClass() {
        return this.isHebrewMode ? 'rtl-editor' : '';
    }

    get hasEmails() {
        return this.emails && this.emails.length > 0;
    }

    get hasMoreEmails() {
        return this.totalEmails > this.currentLimit;
    }

    get modalTitle() {
        if (this.modalMode === 'reply') return this.labels.reply;
        if (this.modalMode === 'forward') return this.labels.forwardEmail;
        return this.labels.newEmail;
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
            '.zip'
        ];
    }

    get sendButtonLabel() {
        if (this.isSending) return this.labels.sending;
        if (this.modalMode === 'reply') return this.labels.sendReply;
        if (this.modalMode === 'forward') return this.labels.forward;
        return this.labels.send;
    }

    get bodyPlaceholder() {
        if (this.modalMode === 'reply') {
            return this.labels.typeReply;
        }
        return this.labels.typeMessage;
    }

    handleToggleLanguage() {
        this.isHebrewMode = !this.isHebrewMode;

        // Save preference to localStorage
        try {
            localStorage.setItem(STORAGE_KEY, this.isHebrewMode.toString());
        } catch (e) {
            console.warn('Could not save to localStorage:', e);
        }

        // Apply RTL styling to rich text editor if modal is open
        if (this.showEmailModal) {
            this.applyRtlToEditor();
        }
    }

    applyRtlToEditor() {
        // Use setTimeout to ensure DOM is updated
        // itamar: 02.03.26 : added eslint flag to enable deploy. TODO: handle this properly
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
        // Apply RTL to editor after render if in Hebrew mode and modal is open
        if (this.isHebrewMode && this.showEmailModal) {
            this.applyRtlToEditor();
        }
    }

    @wire(getEmailHistory, {
        recordId: '$recordId',
        limitCount: '$currentLimit'
    })
    wiredEmails(result) {
        this.wiredEmailResult = result;
        const { data, error } = result;

        if (data) {
            this.emails = data.map((email) => this.processEmail(email));
            this.totalEmails = data.length;
            this.isLoading = false;
        } else if (error) {
            console.error('Error loading emails:', error);
            this.showToast('Error', 'Failed to load email history', 'error');
            this.isLoading = false;
        }
    }

    processEmail(email) {
        const isIncoming = email.incoming;
        const isExpanded = this.expandedEmailId === email.id;

        return {
            ...email,
            Id: email.id, // Keep Id for compatibility
            isExpanded,
            isIncoming,
            directionLabel: isIncoming ? 'Received' : 'Sent',
            addressLabel: isIncoming ? 'From' : 'To',
            displayAddress: isIncoming
                ? email.fromName || email.fromAddress
                : email.toAddress,
            fromDisplay: email.fromName
                ? `${email.fromName} <${email.fromAddress}>`
                : email.fromAddress,
            formattedDate: this.formatDate(email.messageDate),
            formattedDateTime: this.formatDateTime(email.messageDate),
            bodyPreview: email.bodyPreview || this.getBodyPreview(email.body),
            iconName: isIncoming ? 'utility:email' : 'utility:send',
            iconClass: isIncoming
                ? 'slds-icon_container slds-icon-utility-email icon-incoming'
                : 'slds-icon_container slds-icon-utility-send icon-outgoing',
            badgeClass: isIncoming
                ? 'slds-badge slds-badge_success badge-small'
                : 'slds-badge slds-badge_brand badge-small',
            expandIcon: isExpanded
                ? 'utility:chevrondown'
                : 'utility:chevronright',
            rowClass:
                'email-row slds-grid slds-p-vertical_small slds-grid_vertical-align-start' +
                (isExpanded ? ' email-row-expanded' : ''),
            // Map wrapper fields to display fields
            Subject: email.subject,
            TextBody: email.body,
            HtmlBody: email.body,
            FromAddress: email.fromAddress,
            FromName: email.fromName,
            ToAddress: email.toAddress,
            MessageDate: email.messageDate,
            Incoming: email.incoming,
            CcAddress: email.ccAddress,
            HasAttachment: email.hasAttachment
        };
    }

    formatDate(dateString) {
        if (!dateString) return '';
        const date = new Date(dateString);
        const now = new Date();
        const diffDays = Math.floor((now - date) / (1000 * 60 * 60 * 24));

        if (diffDays === 0) {
            return date.toLocaleTimeString('en-US', {
                hour: 'numeric',
                minute: '2-digit',
                hour12: true
            });
        } else if (diffDays < 7) {
            return date.toLocaleDateString('en-US', {
                weekday: 'short',
                hour: 'numeric',
                minute: '2-digit',
                hour12: true
            });
            // itamar: 02.03.26 : added eslint flag to enable deploy. TODO: handle this properly
            // eslint-disable-next-line no-else-return
        } else {
            return date.toLocaleDateString('en-US', {
                month: 'short',
                day: 'numeric',
                year: 'numeric'
            });
        }
    }

    formatDateTime(dateString) {
        if (!dateString) return '';
        const date = new Date(dateString);
        return date.toLocaleDateString('en-US', {
            weekday: 'long',
            month: 'long',
            day: 'numeric',
            year: 'numeric',
            hour: 'numeric',
            minute: '2-digit',
            hour12: true
        });
    }

    formatQuotedDateTime(dateString) {
        if (!dateString) return '';
        const date = new Date(dateString);
        const options = {
            weekday: 'short',
            month: 'short',
            day: 'numeric',
            year: 'numeric',
            hour: 'numeric',
            minute: '2-digit',
            hour12: true
        };
        return date
            .toLocaleDateString('en-US', options)
            .replace(',', '')
            .replace(/(\d{4})/, '$1 at');
    }

    getBodyPreview(body) {
        if (!body) return '';
        const firstLine = body.split('\n')[0];
        return firstLine.length > 100
            ? firstLine.substring(0, 100) + '...'
            : firstLine;
    }

    handleToggleExpand(event) {
        const emailId = event.currentTarget.dataset.id;
        this.expandedEmailId =
            this.expandedEmailId === emailId ? null : emailId;
        this.emails = this.emails.map((email) => this.processEmail(email));
    }

    handleLoadMore() {
        this.currentLimit += 10;
    }

    async handleNewEmail() {
        this.modalMode = 'new';
        this.replyToEmailId = null;
        this.resetModalFields();

        try {
            const defaults = await getEmailDefaults({
                recordId: this.recordId
            });
            if (defaults) {
                this.modalToAddress = defaults.toAddress || '';
                this.modalSubject = defaults.defaultSubject || '';
                this.loadFromAddresses(defaults.fromAddresses);
            }
        } catch (error) {
            console.error('Error loading defaults:', error);
        }

        this.showEmailModal = true;
    }

    async handleReply(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.Id === emailId);

        if (!email) return;

        this.modalMode = 'reply';
        this.replyToEmailId = emailId;
        this.resetModalFields();

        this.modalToAddress = email.FromAddress;
        this.modalCcAddress = email.CcAddress || '';

        let cleanSubject = this.stripRefFromSubject(email.Subject || '');
        cleanSubject = this.stripPrefixesFromSubject(cleanSubject);
        this.modalSubject = 'Re: ' + cleanSubject;

        this.modalBody = '';
        this.modalQuotedText = this.buildQuotedText(email);

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        this.showEmailModal = true;
    }

    async handleForward(event) {
        event.stopPropagation();

        const emailId = event.currentTarget.dataset.id;
        const email = this.emails.find((e) => e.Id === emailId);

        if (!email) return;

        this.modalMode = 'forward';
        this.replyToEmailId = emailId;
        this.resetModalFields();

        this.modalToAddress = '';

        let cleanSubject = this.stripRefFromSubject(email.Subject || '');
        cleanSubject = this.stripPrefixesFromSubject(cleanSubject);
        this.modalSubject = 'Fwd: ' + cleanSubject;

        this.modalBody = this.buildForwardedText(email);

        try {
            const addresses = await getAvailableFromAddresses();
            this.loadFromAddresses(addresses);
        } catch (error) {
            console.error('Error loading from addresses:', error);
        }

        this.showEmailModal = true;
    }

    stripRefFromSubject(subject) {
        if (!subject) return '';
        let cleaned = subject.replace(/\s+[a-zA-Z0-9]{15,18}\s*$/g, '').trim();
        cleaned = cleaned
            .replace(/\s*\[REF:[a-zA-Z0-9]{15,18}\]\s*/g, '')
            .trim();
        return cleaned;
    }

    stripPrefixesFromSubject(subject) {
        if (!subject) return '';
        let cleaned = subject;
        cleaned = cleaned.replace(/\s*[a-zA-Z0-9]{18}\s*/g, ' ');
        cleaned = cleaned.replace(/\s*[a-zA-Z0-9]{15}\s*/g, ' ');
        cleaned = cleaned.replace(/\b(re|fwd):\s*/gi, '').trim();
        cleaned = cleaned
            .replace(/[a-zA-Z0-9]{15,18}\s+Sandbox:?\s*/gi, '')
            .trim();
        cleaned = cleaned.replace(/\s{2,}/g, ' ').trim();
        return cleaned;
    }

    buildQuotedText(email) {
        const senderDisplay = email.FromName
            ? `${email.FromName} <${email.FromAddress}>`
            : email.FromAddress;

        const dateStr = this.formatQuotedDateTime(email.MessageDate);

        let quotedBody = email.TextBody || '';

        if (quotedBody.length > MAX_QUOTED_LENGTH) {
            quotedBody =
                quotedBody.substring(0, MAX_QUOTED_LENGTH) +
                '\n\n[...content truncated...]';
        }

        const lines = [`On ${dateStr} ${senderDisplay} wrote:`, quotedBody];

        return lines.join('\n');
    }

    buildForwardedText(email) {
        const cleanSubject = this.stripRefFromSubject(email.Subject || '');
        const lines = [
            '',
            '',
            '---------- Forwarded message ---------',
            `From: ${email.FromName ? email.FromName + ' <' + email.FromAddress + '>' : email.FromAddress}`,
            `Date: ${this.formatQuotedDateTime(email.MessageDate)}`,
            `Subject: ${cleanSubject}`,
            `To: ${email.ToAddress || ''}`,
            '',
            email.TextBody || ''
        ];

        return lines.join('\n');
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
        // Reset global contact search
        this.showToContactSearch = false;
        this.showCcContactSearch = false;
        this.contactSearchTerm = '';
        this.contactSearchResults = [];
    }

    get hasContactSearchResults() {
        return (
            this.contactSearchResults && this.contactSearchResults.length > 0
        );
    }

    handleToggleToContactSearch() {
        this.showToContactSearch = !this.showToContactSearch;
        if (this.showToContactSearch) {
            this.showCcContactSearch = false;
            this.contactSearchTerm = '';
            this.contactSearchResults = [];
        }
    }

    handleToggleCcContactSearch() {
        this.showCcContactSearch = !this.showCcContactSearch;
        if (this.showCcContactSearch) {
            this.showToContactSearch = false;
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
        this.modalSubject = event.target.value;
    }
    handleModalBodyChange(event) {
        this.modalBody = event.target.value;
    }

    handleUploadFinished(event) {
        const uploadedFiles = event.detail.files;
        const newFiles = uploadedFiles.map((file) => ({
            documentId: file.documentId,
            name: file.name
        }));
        this.attachedFiles = [...this.attachedFiles, ...newFiles];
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
    }

    async handleSendEmail() {
        // Validate
        if (!this.modalToAddress || this.modalToAddress.trim() === '') {
            this.showToast(
                'Error',
                'Please enter a recipient email address.',
                'error'
            );
            return;
        }
        if (!this.modalSubject || this.modalSubject.trim() === '') {
            this.showToast('Error', 'Please enter a subject.', 'error');
            return;
        }

        // For replies, require a message
        if (
            this.modalMode === 'reply' &&
            (!this.modalBody ||
                this.stripHtmlContent(this.modalBody).trim() === '')
        ) {
            this.showToast('Error', 'Please enter a reply message.', 'error');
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

            // Build full body as HTML
            let fullBody = this.modalBody || '';

            // For replies, append the quoted text as styled HTML
            if (this.modalMode === 'reply' && this.modalQuotedText) {
                const quotedHtml =
                    '<br/><br/><div style="border-left: 2px solid #ccc; padding-left: 10px; color: #666;">' +
                    this.modalQuotedText.replace(/\n/g, '<br/>') +
                    '</div>';
                fullBody = fullBody + quotedHtml;
            }

            // Wrap body with RTL div if in Hebrew mode
            if (this.isHebrewMode && fullBody) {
                fullBody = `<div dir="rtl" style="direction: rtl; text-align: right;">${fullBody}</div>`;
            }

            const sentId = await sendEmail({
                recordId: this.recordId,
                toAddress: this.modalToAddress,
                ccAddress: this.modalCcAddress || null,
                bccAddress: this.modalBccAddress || null,
                subject: this.modalSubject,
                body: fullBody,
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

            const successMsg =
                this.modalMode === 'reply'
                    ? 'Reply sent successfully.'
                    : 'Email sent successfully.';
            this.showToast('Success', successMsg, 'success');
            this.handleCloseModal();

            // Refresh email list
            await refreshApex(this.wiredEmailResult);
        } catch (error) {
            console.error('Error sending email:', error);
            this.showToast('Error', this.getErrorMessage(error), 'error');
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

        const MAX_BYTES = 4 * 1024 * 1024;
        const oversized = files.filter((f) => f.size > MAX_BYTES);
        if (oversized.length) {
            const names = oversized.map((f) => f.name).join(', ');
            this.showToast(
                'קובץ גדול מדי',
                `הקבצים הבאים עולים על 4MB ויש לצרפם דרך כפתור "Attachments": ${names}`,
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
                    recordId: this.recordId
                });
                this.attachedFiles = [
                    ...this.attachedFiles,
                    { documentId: contentDocumentId, name: file.name }
                ];
            }
        } catch (err) {
            const msg = err?.body?.message || err?.body?.output?.errors?.[0]?.message || err?.message || 'שגיאה לא ידועה';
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
        if (error?.body?.message) return error.body.message;
        if (error?.message) return error.message;
        if (typeof error === 'string') return error;
        return 'An unexpected error occurred.';
    }

    stripHtmlContent(html) {
        if (!html) return '';
        return html
            .replace(/<[^>]*>/g, '')
            .replace(/&nbsp;/g, ' ')
            .trim();
    }
}