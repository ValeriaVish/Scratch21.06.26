import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { NavigationMixin } from 'lightning/navigation';
import getRequestLogs from '@salesforce/apex/PowerOfAttorneyLwcController.getRequestLogs';

const TYPE_MAP = {
    2: 'נספח א - מסלקה',
    3: 'נספח ב - ביטוח',
    4: 'נספח ה - הר הביטוח',
    5: 'מעטפה'
};

export default class PowerOfAttorneyLogs extends NavigationMixin(
    LightningElement
) {
    @api recordId;

    logs = [];
    hasLogs = false;
    _wiredResult;

    @wire(getRequestLogs, { recordId: '$recordId' })
    wiredLogs(result) {
        this._wiredResult = result;
        if (result.data) {
            this.logs = result.data.map((log) => ({
                Id: log.Id,
                Name: log.Name,
                statusClass:
                    log.status === 'Signed'
                        ? 'badge badge-signed'
                        : 'badge badge-pending',
                statusLabel:
                    log.status === 'Signed'
                        ? 'נחתם'
                        : log.status === 'Pending Signature'
                          ? 'ממתין לחתימה'
                          : log.status || '—',
                type: TYPE_MAP[log.type] || log.type || '—',
                documentLink: log.documentLink || '',
                hasLink: !!log.documentLink,
                channels: this.formatChannels(log),
                createdDate: this.formatDate(log.createdDate)
            }));
            this.hasLogs = this.logs.length > 0;
        }
    }

    formatDate(dt) {
        if (!dt) return '—';
        const d = new Date(dt);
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
    }

    formatChannels(log) {
        const ch = [];
        if (log.whatsapp) ch.push('WhatsApp');
        if (log.sms) ch.push('SMS');
        if (log.email) ch.push('Email');
        return ch.join(', ') || '—';
    }

    get logCount() {
        return this.logs.length;
    }

    handleRowClick(event) {
        const logId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: logId,
                actionName: 'view'
            }
        });
    }

    handleCopyLink(event) {
        event.stopPropagation();
        const link = event.currentTarget.dataset.link;
        if (link) {
            const el = document.createElement('textarea');
            el.value = link;
            el.style.position = 'fixed';
            el.style.opacity = '0';
            document.body.appendChild(el);
            el.select();
            document.execCommand('copy');
            document.body.removeChild(el);
        }
    }

    async handleRefresh() {
        await refreshApex(this._wiredResult);
    }
}