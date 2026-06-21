import { LightningElement, api } from 'lwc';
import sendMultiChannel from '@salesforce/apex/SendFormsLinkController.sendMultiChannel';

export default class SendFormsLink extends LightningElement {
    @api recordId;

    // Channels
    viaWhatsapp = false;
    viaSms = false;
    viaEmail = false;
    viaLink = false;

    // Fields
    phone = '';
    email = '';

    // State
    isSending = false;
    successMessage = '';
    errorMessage = '';
    noSlugError = false;
    generatedUrl = '';
    whatsappUrl = '';
    copied = false;

    get isReady() {
        return !this.noSlugError;
    }

    get needsPhone() {
        return this.viaWhatsapp || this.viaSms;
    }
    get needsEmail() {
        return this.viaEmail;
    }
    get hasChannelSelected() {
        return this.viaWhatsapp || this.viaSms || this.viaEmail || this.viaLink;
    }

    get isSendDisabled() {
        if (this.isSending) return true;
        if (!this.hasChannelSelected) return true;
        if (this.needsPhone && !this.phone) return true;
        if (this.needsEmail && !this.email) return true;
        return false;
    }

    get sendHint() {
        if (!this.hasChannelSelected) return 'יש לבחור ערוץ שליחה';
        if (this.needsPhone && !this.phone) return 'יש למלא מספר טלפון';
        if (this.needsEmail && !this.email) return 'יש למלא כתובת אימייל';
        return '';
    }

    // Channel classes
    get whatsappClass() {
        return this.viaWhatsapp ? 'channel-chip selected wa' : 'channel-chip';
    }
    get smsClass() {
        return this.viaSms ? 'channel-chip selected sms' : 'channel-chip';
    }
    get emailClass() {
        return this.viaEmail ? 'channel-chip selected em' : 'channel-chip';
    }
    get linkClass() {
        return this.viaLink ? 'channel-chip selected lnk' : 'channel-chip';
    }

    // Toggles
    toggleWhatsapp() {
        this.viaWhatsapp = !this.viaWhatsapp;
        this.clearResults();
    }
    toggleSms() {
        this.viaSms = !this.viaSms;
        this.clearResults();
    }
    toggleEmail() {
        this.viaEmail = !this.viaEmail;
        this.clearResults();
    }
    toggleLink() {
        this.viaLink = !this.viaLink;
        this.clearResults();
    }

    handlePhone(e) {
        this.phone = e.target.value;
    }
    handleEmail(e) {
        this.email = e.target.value;
    }

    clearResults() {
        this.successMessage = '';
        this.errorMessage = '';
        this.generatedUrl = '';
        this.whatsappUrl = '';
        this.copied = false;
    }

    async handleSend() {
        if (this.isSendDisabled) return;
        this.isSending = true;
        this.clearResults();

        try {
            const result = await sendMultiChannel({
                phone: this.phone,
                email: this.email,
                viaWhatsapp: this.viaWhatsapp,
                viaSms: this.viaSms,
                viaEmail: this.viaEmail
            });

            if (result.success) {
                const url = result.url;

                // Generate link for copy
                if (this.viaLink) {
                    this.generatedUrl = url;
                }

                // WhatsApp deep link
                if (this.viaWhatsapp && this.phone) {
                    const cleanPhone = this.phone.replace(/[^0-9]/g, '');
                    const intlPhone = cleanPhone.startsWith('0')
                        ? '972' + cleanPhone.substring(1)
                        : cleanPhone;
                    const waText = encodeURIComponent(
                        'שלום, הנה קישור לחתימה על ייפוי כוח:\n' + url
                    );
                    this.whatsappUrl =
                        'https://wa.me/' + intlPhone + '?text=' + waText;
                }

                // SMS deep link
                if (this.viaSms && this.phone) {
                    const smsBody = encodeURIComponent(
                        'קישור לחתימה על ייפוי כוח: ' + url
                    );
                    window.open(
                        'sms:' + this.phone + '?body=' + smsBody,
                        '_blank'
                    );
                }

                this.successMessage = result.message || 'הפעולה בוצעה בהצלחה';
            } else {
                if (result.error && result.error.includes('slug')) {
                    this.noSlugError = true;
                }
                this.errorMessage = result.error;
            }
        } catch (error) {
            this.errorMessage = error.body
                ? error.body.message
                : 'שגיאה לא צפויה';
        } finally {
            this.isSending = false;
        }
    }

    handleCopyUrl() {
        const el = document.createElement('textarea');
        el.value = this.generatedUrl;
        el.style.position = 'fixed';
        el.style.opacity = '0';
        document.body.appendChild(el);
        el.select();
        document.execCommand('copy');
        document.body.removeChild(el);
        this.copied = true;
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            this.copied = false;
        }, 2000);
    }
}