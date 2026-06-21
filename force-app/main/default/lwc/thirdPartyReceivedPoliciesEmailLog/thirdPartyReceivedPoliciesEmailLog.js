import { LightningElement, api, wire, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { subscribe, unsubscribe, onError } from 'lightning/empApi';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getEmailLog from '@salesforce/apex/ThirdPartyEmailLogController.getEmailLog';
import getLoadOptions from '@salesforce/apex/ThirdPartyEmailLogController.getLoadOptions';

// Matches bare URLs or angle-bracket-wrapped URLs: <https://...>
const URL_REGEX = /<(https?:\/\/[^\s<>"]+)>|(https?:\/\/[^\s<>"]+)/gi;
let segmentIdCounter = 0;

export default class ThirdPartyReceivedPoliciesEmailLog extends NavigationMixin(
    LightningElement
) {
    @api recordId;

    @track emailEntries = [];
    @track loadOptions = [];
    @track selectedLoadId = null;
    @track isLoading = false;
    @track error;
    @track directionClass = 'rtl';
    @track isHebrew = true;

    wiredEmailLogResult;
    wiredLoadOptionsResult;
    subscription = null;
    channelName = '/event/ProFin__Insurance_Files_Received__e';

    expandedIds = new Set();

    acceptedFormats = [
        '.pdf',
        '.doc',
        '.docx',
        '.xls',
        '.xlsx',
        '.png',
        '.jpg',
        '.jpeg'
    ];

    @wire(getLoadOptions, { recordId: '$recordId' })
    wiredLoadOptions(result) {
        this.wiredLoadOptionsResult = result;
        const { data, error } = result;
        if (data) {
            this.loadOptions = data;
        } else if (error) {
            console.error('Error loading load options:', error);
        }
    }

    @wire(getEmailLog, {
        recordId: '$recordId',
        loadIdentifierId: '$selectedLoadId'
    })
    wiredEmailLog(result) {
        this.wiredEmailLogResult = result;
        const { data, error } = result;
        this.isLoading = true;

        if (data) {
            this.emailEntries = this.buildThreadedList(data).map((entry) =>
                this.mapEntry(entry)
            );
            this.error = undefined;
            this.isLoading = false;
        } else if (error) {
            this.error =
                error.body?.message ||
                error.message ||
                'Error loading email log';
            this.emailEntries = [];
            this.isLoading = false;
        }
    }

    connectedCallback() {
        this.setDirectionBasedOnLang();
        this.subscribeToEvent();
        this.registerErrorListener();
    }

    disconnectedCallback() {
        this.unsubscribeFromEvent();
    }

    setDirectionBasedOnLang() {
        const userLang = document.documentElement.getAttribute('lang');
        this.directionClass = ['ar', 'he'].includes(
            (userLang || '').substring(0, 2)
        )
            ? 'rtl'
            : 'ltr';
        this.isHebrew = this.directionClass === 'rtl';
    }

    subscribeToEvent() {
        const messageCallback = (response) => {
            if (response.data && response.data.payload) {
                const eventRecordId =
                    response.data.payload.ProFin__Record_Id__c;
                if (eventRecordId && this.recordId) {
                    const eventNorm = String(eventRecordId)
                        .substring(0, 15)
                        .toUpperCase();
                    const compNorm = String(this.recordId)
                        .substring(0, 15)
                        .toUpperCase();
                    if (eventNorm === compNorm) {
                        // eslint-disable-next-line @lwc/lwc/no-async-operation
                        setTimeout(() => {
                            if (this.wiredEmailLogResult) {
                                refreshApex(this.wiredEmailLogResult).catch(
                                    (err) => {
                                        console.error(
                                            'Error refreshing email log:',
                                            err
                                        );
                                    }
                                );
                            }
                        }, 500);
                    }
                }
            }
        };

        subscribe(this.channelName, -1, messageCallback)
            .then((response) => {
                this.subscription = response;
            })
            .catch((err) => {
                console.error('Error subscribing to platform event:', err);
            });
    }

    unsubscribeFromEvent() {
        if (this.subscription) {
            unsubscribe(this.subscription, () => {
                this.subscription = null;
            });
        }
    }

    registerErrorListener() {
        onError((error) => {
            console.error('Platform event error:', error);
        });
    }

    handleLoadFilterChange(event) {
        const val = event.detail.value;
        this.selectedLoadId = val === 'all' ? null : val;
    }

    handleRowClick(event) {
        const inputId = event.currentTarget.dataset.id;
        if (this.expandedIds.has(inputId)) {
            this.expandedIds.delete(inputId);
        } else {
            this.expandedIds.add(inputId);
        }

        if (this.wiredEmailLogResult && this.wiredEmailLogResult.data) {
            this.emailEntries = this.buildThreadedList(
                this.wiredEmailLogResult.data
            ).map((entry) => this.mapEntry(entry));
        }
    }

    handleUploadFinished(event) {
        const uploadedFiles = event.detail.files;
        const inputId = event.currentTarget.dataset.id;

        const count = uploadedFiles ? uploadedFiles.length : 0;
        const message =
            count === 1
                ? this.isHebrew
                    ? 'הקובץ הועלה בהצלחה ונוסף לטבלת הפוליסות'
                    : 'File uploaded successfully and added to the Policies table'
                : this.isHebrew
                  ? `${count} קבצים הועלו בהצלחה ונוספו לטבלת הפוליסות`
                  : `${count} files uploaded successfully and added to the Policies table`;

        this.dispatchEvent(
            new ShowToastEvent({
                title: this.isHebrew ? 'הצלחה' : 'Success',
                message: message,
                variant: 'success'
            })
        );

        // Expand the row so badge update is visible
        this.expandedIds.add(inputId);

        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            if (this.wiredEmailLogResult) {
                refreshApex(this.wiredEmailLogResult).catch((err) => {
                    console.error('Error refreshing after upload:', err);
                });
            }
        }, 500);
    }

    handleAttachmentClick(event) {
        event.stopPropagation();
        const contentDocumentId = event.currentTarget.dataset.docId;
        if (!contentDocumentId) {
            return;
        }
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

    // Splits body text into plain-text and URL segments for safe template rendering
    parseBodySegments(text) {
        if (!text) {
            return [];
        }
        const segments = [];
        let lastIndex = 0;
        let match;
        URL_REGEX.lastIndex = 0;

        // eslint-disable-next-line no-cond-assign
        while ((match = URL_REGEX.exec(text)) !== null) {
            if (match.index > lastIndex) {
                segments.push({
                    key: `s${segmentIdCounter++}`,
                    isText: true,
                    isLink: false,
                    value: text.slice(lastIndex, match.index)
                });
            }
            // match[1] = URL from <https://...>, match[2] = bare URL
            const href = match[1] || match[2];
            let label;
            try {
                label = new URL(href).hostname;
            } catch (_) {
                label = href;
            }
            segments.push({
                key: `s${segmentIdCounter++}`,
                isText: false,
                isLink: true,
                value: label,
                href
            });
            lastIndex = match.index + match[0].length;
        }

        if (lastIndex < text.length) {
            segments.push({
                key: `s${segmentIdCounter++}`,
                isText: true,
                isLink: false,
                value: text.slice(lastIndex)
            });
        }

        return segments;
    }

    // Groups flat Apex list into threaded order: outbound parent followed by its inbound replies
    buildThreadedList(flatList) {
        // threadKey → { parent: entry|null, replies: entry[] }
        const threads = new Map();
        const standalones = [];

        for (const entry of flatList) {
            const carrierId = entry.carrierId;
            const loadId = entry.loadId;

            if (!carrierId) {
                standalones.push({ ...entry, isReply: false });
                continue;
            }

            const key = carrierId + '|' + (loadId || '');
            if (!threads.has(key)) {
                threads.set(key, { parent: null, replies: [] });
            }
            const thread = threads.get(key);

            if (entry.direction === 'Outbound') {
                if (thread.parent === null) {
                    thread.parent = entry;
                } else {
                    // Multiple outbounds for same carrier+load: keep earliest as parent
                    const existingTime = thread.parent.emailDateTime
                        ? new Date(thread.parent.emailDateTime).getTime()
                        : 0;
                    const newTime = entry.emailDateTime
                        ? new Date(entry.emailDateTime).getTime()
                        : 0;
                    if (newTime < existingTime) {
                        standalones.push({ ...thread.parent, isReply: false });
                        thread.parent = entry;
                    } else {
                        standalones.push({ ...entry, isReply: false });
                    }
                }
            } else {
                thread.replies.push(entry);
            }
        }

        const result = [];

        // Emit threads: parent first, then replies sorted by date
        for (const thread of threads.values()) {
            if (thread.parent) {
                result.push({ ...thread.parent, isReply: false });
                const sortedReplies = [...thread.replies].sort((a, b) => {
                    const aTime = a.emailDateTime
                        ? new Date(a.emailDateTime).getTime()
                        : 0;
                    const bTime = b.emailDateTime
                        ? new Date(b.emailDateTime).getTime()
                        : 0;
                    return aTime - bTime;
                });
                for (const reply of sortedReplies) {
                    result.push({
                        ...reply,
                        isReply: true,
                        parentInputId: thread.parent.inputId
                    });
                }
            } else {
                // Inbound(s) with no matching outbound — show as standalone
                for (const reply of thread.replies) {
                    result.push({ ...reply, isReply: false });
                }
            }
        }

        // Append standalones at the end
        result.push(...standalones);

        return result;
    }

    mapEntry(entry) {
        const isExpanded = this.expandedIds.has(entry.inputId);
        const isInbound = entry.direction === 'Inbound';
        const isOutbound = entry.direction === 'Outbound';
        const isReply = entry.isReply === true;

        let rowClass = 'table-row';
        if (isReply) {
            rowClass += ' table-row-reply';
        }
        if (isExpanded) {
            rowClass += ' table-row-expanded';
        }

        return {
            ...entry,
            isExpanded,
            isInbound,
            isOutbound,
            isReply,
            expandedRowKey: entry.inputId + '_expanded',
            bodySegments: this.parseBodySegments(entry.body),
            directionLabel: isInbound
                ? this.isHebrew
                    ? 'התקבל'
                    : 'Received'
                : this.isHebrew
                  ? 'נשלח'
                  : 'Sent',
            directionIcon: isInbound
                ? isReply
                    ? 'utility:reply'
                    : 'utility:reply'
                : 'utility:forward',
            directionBadgeClass: isInbound
                ? 'direction-badge direction-badge-inbound'
                : 'direction-badge direction-badge-outbound',
            formattedDate: this.formatDate(entry.emailDateTime),
            formattedTime: this.formatTime(entry.emailDateTime),
            rowClass,
            expandIcon: isExpanded ? 'utility:chevronup' : 'utility:chevrondown'
        };
    }

    formatDate(dateValue) {
        if (!dateValue) {
            return '';
        }
        const d = new Date(dateValue);
        const day = String(d.getDate()).padStart(2, '0');
        const month = String(d.getMonth() + 1).padStart(2, '0');
        const year = d.getFullYear();
        return `${day}/${month}/${year}`;
    }

    formatTime(dateValue) {
        if (!dateValue) {
            return '';
        }
        const d = new Date(dateValue);
        const hours = String(d.getHours()).padStart(2, '0');
        const minutes = String(d.getMinutes()).padStart(2, '0');
        return `${hours}:${minutes}`;
    }

    get containerClass() {
        return `email-log-wrapper ${this.directionClass}`;
    }

    get hasNoData() {
        return !this.isLoading && !this.error && this.emailEntries.length === 0;
    }

    get hasLoadOptions() {
        return this.loadOptions && this.loadOptions.length > 0;
    }

    translateLoadStatus(status) {
        if (!this.isHebrew || !status) {
            return status;
        }
        const translations = {
            Processing: 'בעיבוד',
            'Waiting For Data': 'ממתין לנתונים',
            'Partial Data Received': 'התקבלו נתונים חלקיים',
            'All Carriers Responded (More May Arrive)':
                'כל החברות הגיבו (ייתכנו עוד)',
            Failed: 'נכשל'
        };
        return translations[status] || status;
    }

    get loadComboboxOptions() {
        const allOption = {
            label: this.isHebrew ? 'כל הבקשות' : 'All Requests',
            value: 'all'
        };
        const options = (this.loadOptions || []).map((opt) => {
            const translatedStatus = this.translateLoadStatus(opt.status);
            const datePart = opt.label.split(' | ')[0];
            const label = translatedStatus
                ? `${datePart} | ${translatedStatus}`
                : datePart;
            return { label, value: opt.loadId };
        });
        return [allOption, ...options];
    }

    // Labels (Hebrew/English)
    get labelEmailCommunicationLog() {
        return this.isHebrew ? 'יומן תקשורת אימייל' : 'Email Communication Log';
    }

    get labelAllRequests() {
        return this.isHebrew ? 'כל הבקשות' : 'All Requests';
    }

    get labelNoEmails() {
        return this.isHebrew ? 'אין אימיילים' : 'No Emails';
    }

    get labelNoEmailsDescription() {
        return this.isHebrew
            ? 'לא נמצאה תקשורת אימייל עם חברות הביטוח'
            : 'No email communication found with insurance companies';
    }

    get labelDirection() {
        return this.isHebrew ? 'כיוון' : 'Direction';
    }

    get labelCarrier() {
        return this.isHebrew ? 'חברה' : 'Carrier';
    }

    get labelSubject() {
        return this.isHebrew ? 'נושא' : 'Subject';
    }

    get labelDate() {
        return this.isHebrew ? 'תאריך' : 'Date';
    }

    get labelTime() {
        return this.isHebrew ? 'שעה' : 'Time';
    }

    get labelAttachment() {
        return this.isHebrew ? 'קובץ מצורף' : 'Attachment';
    }

    get labelAttached() {
        return this.isHebrew ? 'מצורף' : 'Attached';
    }

    get labelNoAttachment() {
        return this.isHebrew ? 'ללא קובץ' : 'No Attachment';
    }

    get labelSender() {
        return this.isHebrew ? 'שולח:' : 'Sender:';
    }

    get labelReceiver() {
        return this.isHebrew ? 'נמען:' : 'Receiver:';
    }

    get labelUploadHint() {
        return this.isHebrew
            ? 'הורדת קובץ מהחברה? העלה אותו כאן כדי להוסיף אותו לטבלת הפוליסות.'
            : 'Downloaded a file from the carrier? Upload it here to add it to the Policies table.';
    }

    get labelUploadFile() {
        return this.isHebrew ? 'העלה קובץ' : 'Upload File';
    }

    get labelClickToExpand() {
        return this.isHebrew ? 'לחץ להרחבה' : 'Click to expand';
    }

    get labelOpenFile() {
        return this.isHebrew ? 'לחץ לפתיחת הקובץ' : 'Click to open file';
    }
}