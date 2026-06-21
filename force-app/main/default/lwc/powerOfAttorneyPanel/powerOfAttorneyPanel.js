import { LightningElement, api, track, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import getContactData from '@salesforce/apex/PowerOfAttorneyLwcController.getContactData';
import sendPowerOfAttorney from '@salesforce/apex/PowerOfAttorneyLwcController.sendPowerOfAttorney';
import savePhoneApproval from '@salesforce/apex/PowerOfAttorneyLwcController.savePhoneApproval';

export default class PowerOfAttorneyPanel extends LightningElement {
    @api recordId;
    @api agencyId;

    @track data = {};
    isLoading = true;
    noNationalId = false;

    // Document selections
    nispahA = false;
    nispahB = false;
    nispahE = false;

    // Channels
    channelWhatsapp = false;
    channelSms = false;
    channelEmail = false;
    channelLink = false;

    // State
    approvedByPhone = false;
    @track selectedFamilyIds = [];
    isSending = false;
    successMessage = '';
    errorMessage = '';
    // Link-only generation (async — link lands after the Queueable callout)
    isGeneratingLink = false;
    _linkPollAttempts = 0;
    _linkPollTimer = null;
    _prevDocumentLink = '';

    // Optimistic sent state — set immediately after a successful send so the
    // badge appears without waiting for the async queueable to finish.
    _sentWhatsapp = false;
    _sentSms = false;

    _wiredResult;

    @wire(getContactData, { recordId: '$recordId' })
    wiredData(result) {
        this._wiredResult = result;
        const { data, error } = result;
        this.isLoading = false;
        if (data) {
            this.data = data;
            if (!data.nationalId) {
                this.noNationalId = true;
            }
        } else if (error) {
            this.errorMessage = error.body
                ? error.body.message
                : 'שגיאה בטעינת נתונים';
        }
    }

    get isReady() {
        return !this.isLoading && !this.noNationalId && this.data.name;
    }

    get documentLink() {
        return this.data.documentLink || '';
    }

    get documentDateFormatted() {
        if (!this.data.documentDate) return '';
        try {
            const d = new Date(this.data.documentDate);
            return (
                d.toLocaleDateString('he-IL', {
                    day: '2-digit',
                    month: '2-digit',
                    year: 'numeric'
                }) +
                ' ' +
                d.toLocaleTimeString('he-IL', {
                    hour: '2-digit',
                    minute: '2-digit'
                })
            );
        } catch (e) {
            return '';
        }
    }

    // ── Dynamic row classes ──
    get nispahAClass() {
        return this.data.nispahASent ? 'doc-row is-sent' : 'doc-row';
    }
    get nispahBClass() {
        return this.data.nispahBSent ? 'doc-row is-sent' : 'doc-row';
    }
    get nispahEClass() {
        let cls = 'doc-row';
        if (this.data.nispahESent) cls += ' is-sent';
        else if (this.nispahEMissingData) cls += ' is-blocked';
        return cls;
    }
    get isWhatsappSent() {
        return this.data.whatsappSent || this._sentWhatsapp;
    }
    get isSmsSent() {
        return this.data.smsSent || this._sentSms;
    }
    get whatsappClass() {
        if (this.missingPhone) return 'channel-row is-blocked';
        if (this.isWhatsappSent) return 'channel-row is-sent';
        return 'channel-row';
    }
    get smsClass() {
        if (this.missingPhone) return 'channel-row is-blocked';
        if (this.isSmsSent) return 'channel-row is-sent';
        return 'channel-row';
    }
    get emailClass() {
        return this.missingEmail ? 'channel-row is-blocked' : 'channel-row';
    }

    // Clickable logic (show checkbox only when clickable)
    get nispahAClickable() {
        return !this.data.nispahASent;
    }
    get nispahBClickable() {
        return !this.data.nispahBSent;
    }
    get nispahEClickable() {
        return !this.data.nispahESent && !this.nispahEMissingData;
    }
    get hasPhone() {
        return !!this.data.mobilePhone;
    }
    get hasEmail() {
        return !!this.data.email;
    }

    // Disable logic
    get nispahADisabled() {
        return this.data.nispahASent === true;
    }

    get nispahBDisabled() {
        return this.data.nispahBSent === true;
    }

    get nispahEDisabled() {
        return this.data.nispahESent === true || this.nispahEMissingData;
    }

    get nispahEMissingData() {
        return !this.data.hasBirthdate || !this.data.hasIdIssueDate;
    }

    get nispahAGeneratedOnly() {
        return this.data.nispahAExists === true && !this.data.nispahASent;
    }
    get nispahBGeneratedOnly() {
        return this.data.nispahBExists === true && !this.data.nispahBSent;
    }
    get nispahEGeneratedOnly() {
        return this.data.nispahEExists === true && !this.data.nispahESent;
    }

    get nispahEWarning() {
        if (!this.data.hasIdIssueDate && !this.data.hasBirthdate)
            return 'חסר תאריך הנפקה + לידה';
        if (!this.data.hasIdIssueDate) return 'חסר תאריך הנפקה';
        if (!this.data.hasBirthdate) return 'חסר תאריך לידה';
        return '';
    }

    get missingPhone() {
        return !this.data.mobilePhone;
    }

    get missingEmail() {
        return !this.data.email;
    }

    get hasWarnings() {
        return this.missingPhone || this.missingEmail;
    }

    get noDocSelected() {
        return !this.nispahA && !this.nispahB && !this.nispahE;
    }

    get noChannelSelected() {
        return (
            !this.channelWhatsapp &&
            !this.channelSms &&
            !this.channelEmail &&
            !this.channelLink
        );
    }

    get channelsSendDisabled() {
        return this.noDocSelected;
    }

    get whatsappDisabled() {
        return this.missingPhone || this.noDocSelected;
    }
    get smsDisabled() {
        return this.missingPhone || this.noDocSelected;
    }
    get emailDisabled() {
        return this.missingEmail || this.noDocSelected;
    }

    get isSendDisabled() {
        return (
            this.noDocSelected ||
            this.noChannelSelected ||
            this.isSending ||
            this.isGeneratingLink
        );
    }

    get isBusy() {
        return this.isSending || this.isGeneratingLink;
    }

    get linkClass() {
        return this.noDocSelected ? 'channel-row is-blocked' : 'channel-row';
    }

    get linkDisabled() {
        return this.noDocSelected;
    }

    // Handlers
    handleNispahA(event) {
        this.nispahA = event.target.checked;
        this.clearMessages();
    }
    handleNispahB(event) {
        this.nispahB = event.target.checked;
        this.clearMessages();
    }
    handleNispahE(event) {
        this.nispahE = event.target.checked;
        this.clearMessages();
    }

    handleWhatsapp(event) {
        this.channelWhatsapp = event.target.checked;
    }
    handleSms(event) {
        this.channelSms = event.target.checked;
    }
    handleEmail(event) {
        this.channelEmail = event.target.checked;
    }
    handleLink(event) {
        this.channelLink = event.target.checked;
    }
    handleApproval(event) {
        const checked = event.target.checked;
        this.approvedByPhone = checked;
        savePhoneApproval({ recordId: this.recordId, approved: checked })
            .then(() => {
                notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            })
            .catch((error) => {
                this.errorMessage = error.body
                    ? error.body.message
                    : 'שגיאה בשמירת אישור טלפוני';
                this.approvedByPhone = !checked;
            });
    }

    handleCopyLink() {
        const link = this.data.documentLink;
        if (link) {
            const el = document.createElement('textarea');
            el.value = link;
            el.style.position = 'fixed';
            el.style.opacity = '0';
            document.body.appendChild(el);
            el.select();
            document.execCommand('copy');
            document.body.removeChild(el);
            this.successMessage = 'הקישור הועתק';
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                this.successMessage = '';
            }, 2000);
        }
    }

    handleFamilyToggle(event) {
        const id = event.target.value;
        if (event.target.checked) {
            this.selectedFamilyIds = [...this.selectedFamilyIds, id];
        } else {
            this.selectedFamilyIds = this.selectedFamilyIds.filter(
                (f) => f !== id
            );
        }
    }

    async handleRefresh() {
        this.isLoading = true;
        this.clearMessages();
        await refreshApex(this._wiredResult);
        this.isLoading = false;
    }

    clearMessages() {
        this.successMessage = '';
        this.errorMessage = '';
    }

    async handleSend() {
        if (this.isSendDisabled) return;
        // Compute BEFORE any reset — reset clears channelLink.
        const linkOnly =
            this.channelLink &&
            !this.channelWhatsapp &&
            !this.channelSms &&
            !this.channelEmail;
        this.isSending = true;
        this.clearMessages();

        try {
            const result = await sendPowerOfAttorney({
                recordId: this.recordId,
                nispahA: this.nispahA,
                nispahB: this.nispahB,
                nispahC: this.nispahE,
                whatsapp: this.channelWhatsapp,
                sms: this.channelSms,
                email: this.channelEmail,
                familyMemberIds: this.selectedFamilyIds,
                agencyId: this.agencyId || '',
                linkOnly: linkOnly
            });

            if (result.success) {
                if (linkOnly) {
                    // Enqueue succeeded != link created. The link is written by
                    // the async Queueable; poll until it appears, then claim
                    // success. Snapshot the prior link so we wait for the NEW one
                    // (dirty-table case where an older link already shows).
                    this._prevDocumentLink = this.data.documentLink || '';
                    this.resetSelections();
                    this.startLinkPoll();
                } else {
                    this.successMessage = result.message;
                    if (this.channelWhatsapp) this._sentWhatsapp = true;
                    if (this.channelSms) this._sentSms = true;
                    this.resetSelections();
                    await refreshApex(this._wiredResult);
                }
            } else {
                this.errorMessage = result.error || 'שגיאה בשליחה';
            }
        } catch (error) {
            this.errorMessage = error.body
                ? error.body.message
                : 'שגיאה לא צפויה';
        } finally {
            this.isSending = false;
        }
    }

    resetSelections() {
        this.nispahA = false;
        this.nispahB = false;
        this.nispahE = false;
        this.channelWhatsapp = false;
        this.channelSms = false;
        this.channelEmail = false;
        this.channelLink = false;
    }

    startLinkPoll() {
        this.isGeneratingLink = true;
        this.successMessage = '';
        this.errorMessage = '';
        this._linkPollAttempts = 0;
        this.pollLinkOnce();
    }

    pollLinkOnce() {
        this._linkPollAttempts += 1;
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        this._linkPollTimer = setTimeout(async () => {
            await refreshApex(this._wiredResult);
            const link = this.data && this.data.documentLink;
            if (link && link !== this._prevDocumentLink) {
                this.isGeneratingLink = false;
                this.successMessage = 'הקישור נוצר בהצלחה';
                // eslint-disable-next-line @lwc/lwc/no-async-operation
                setTimeout(() => {
                    this.successMessage = '';
                }, 2500);
            } else if (this._linkPollAttempts >= 12) {
                this.isGeneratingLink = false;
                this.errorMessage = 'הקישור עדיין נוצר — נסה לרענן בעוד רגע';
            } else {
                this.pollLinkOnce();
            }
        }, 1500);
    }

    disconnectedCallback() {
        if (this._linkPollTimer) {
            clearTimeout(this._linkPollTimer);
            this._linkPollTimer = null;
        }
    }
}