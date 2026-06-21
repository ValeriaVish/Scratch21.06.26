import { LightningElement, api, track } from 'lwc';
import getLifePolicies from '@salesforce/apex/LifePolicyDataTableControllerContact.getRelatedLifePolicies';
import shouldRefresh from '@salesforce/apex/PoliciesController.shouldRefresh';
import { NavigationMixin } from 'lightning/navigation';
import { updateRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import {
    subscribe,
    unsubscribe,
    onError,
    isEmpEnabled
} from 'lightning/empApi';

export default class AgentRecommendationsFromContactDataTable extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    @track lifePolicies;
    _allPolicies = [];
    @track isMainLoading = true;
    @track wiredResult;
    @track draftValues = [];
    sortedBy = 'Name';
    sortedDirection = 'asc';
    searchTerm = '';

    _searchDebounce;

    @track cdcSubs = []; // subscriptions we open
    @track _cdcTimer;
    lifeCdc = '/data/ProFin__Life_Policy__ChangeEvent';

    connectedCallback() {
        this.fetchLifePolicies();
        this.subscribeCdc();
    }

    disconnectedCallback() {
        (this.cdcSubs || []).forEach((sub) => {
            try {
                unsubscribe(sub, () => {});
            } catch (e) {
                // Ignore unsubscribe errors
            }
        });
        this.cdcSubs = [];
    }

    _getCurrentPolicyIds() {
        const ids = new Set();
        (this.wiredResult || []).forEach((p) => ids.add(p.Id));
        return ids;
    }

    subscribeCdc() {
        if (!isEmpEnabled || !isEmpEnabled()) return;

        onError((err) => console.error('EMP API error', JSON.stringify(err)));
        [this.lifeCdc].forEach((ch) => {
            subscribe(ch, -1, (msg) => this.handleCdcMessage(ch, msg))
                .then((sub) => this.cdcSubs.push(sub))
                .catch((e) => console.error('Subscribe failed', ch, e));
        });
    }

    async handleCdcMessage(channel, message) {
        try {
            const p = message?.data?.payload || {};
            console.log('CDC payload: ', JSON.stringify(p, null, 2));
            const hdr = p.ChangeEventHeader || p.changeEventHeader; // be tolerant to casing

            if (!hdr) return;

            const ids = hdr.recordIds || [];

            if (!ids.length) return;

            const op = hdr.changeType;
            if (!op || !['CREATE', 'UPDATE', 'DELETE', 'UNDELETE'].includes(op))
                return;

            const changed = hdr.changedFields || [];

            const parentLookups = [
                'ProFin__Insured_Person__c',
                'ProFin__Potential__c',
                'ProFin__Lead__c'
            ];

            const parentLookupChanged = parentLookups.some((f) =>
                changed.includes(f)
            );

            const policyId = ids[0];
            const currentIds = this._getCurrentPolicyIds();
            console.log(JSON.stringify(currentIds, null, 2));
            const isCurrentlyListed = currentIds.has(policyId);
            console.log(JSON.stringify(currentIds, null, 2));
            const needRefresh = await shouldRefresh({
                policyId: policyId,
                currentParentId: this.recordId
            });
            if (
                needRefresh ||
                (parentLookupChanged && isCurrentlyListed) ||
                (op === 'DELETE' && isCurrentlyListed)
            ) {
                const nocache = Date.now();
                clearTimeout(this._cdcTimer);
                this.isMainLoading = true;
                // eslint-disable-next-line @lwc/lwc/no-async-operation
                this._cdcTimer = setTimeout(
                    () => this.fetchLifePolicies(nocache),
                    600
                );
            }
        } catch (e) {
            console.error(
                'CDC refresh error:',
                e?.message || e,
                e?.stack || ''
            );
        }
    }

    async fetchLifePolicies(nocache = null) {
        try {
            this.wiredResult = await getLifePolicies({
                ClientId: this.recordId,
                nocache
            });
            if (this.wiredResult) {
                // keep a pristine copy for filtering
                this._allPolicies = JSON.parse(
                    JSON.stringify(this.wiredResult)
                );
                this.applyFilterAndSort(); // render initial
            } else {
                // console.error('getLifePolicies error:', error);
            }
        } catch (error) {
            const message =
                error?.body?.message ||
                error?.message ||
                error?.statusText ||
                'Unknown error';
            console.error('Error fetching life info:', message);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה',
                    message: `Error fetching life policies ${message}`,
                    variant: 'error'
                })
            );
        } finally {
            this.isMainLoading = false;
        }
    }

    // === Save ===
    async onSaveButtonClicked(event) {
        const drafts = event.detail?.draftValues || [];
        if (!drafts.length) return;

        const recordInputs = drafts.map((d) => ({
            fields: {
                Id: d.Id,
                ProFin__Agent_Recommendations__c:
                    d.ProFin__Agent_Recommendations__c
            }
        }));

        try {
            await Promise.all(recordInputs.map((ri) => updateRecord(ri)));
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'נשמר בהצלחה',
                    message: 'המלצות הסוכן עודכנו בהצלחה',
                    variant: 'success'
                })
            );
            this.draftValues = [];
            await refreshApex(this.wiredResult);
        } catch (e) {
            let msg = e?.body?.message || e?.message || 'Unknown error';
            if (e?.body?.output?.errors?.length) {
                msg = e.body.output.errors.map((er) => er.message).join(' | ');
            }
            if (e?.body?.output?.fieldErrors) {
                const fieldMsgs = Object.values(e.body.output.fieldErrors)
                    .flat()
                    .map((er) => er.message);
                msg = `${msg} | ${fieldMsgs.join(' | ')}`;
            }
            // eslint-disable-next-line no-console
            console.error('update error:', e);
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'שגיאה',
                    message: msg,
                    variant: 'error'
                })
            );
        }
    }

    onCancelButtonClicked() {
        this.draftValues = [];
    }

    // === Columns ===
    columns = [
        {
            label: 'שם המוצר',
            fieldName: 'Name',
            type: 'button', // 👈 make it clickable
            typeAttributes: {
                label: { fieldName: 'Name' },
                variant: 'base',
                name: 'view_record'
            },
            sortable: true
        },
        {
            label: 'יצרן',
            fieldName: 'carrierName',
            type: 'text',
            sortable: true
        },
        {
            label: 'מס׳ מוצר',
            fieldName: 'ProFin__Policy_Number__c',
            type: 'text',
            sortable: true
        },
        {
            label: 'מסלולי השקעה',
            fieldName: 'ProFin__Investment_Routes__c',
            type: 'text',
            sortable: true
        },
        {
            label: 'דמנה״ל מצבירה',
            fieldName: 'ProFin__Total_Management_Fee_Rate_from_Savings__c',
            type: 'text',
            sortable: true
        },
        {
            label: 'דמנה״ל הפקדה',
            fieldName: 'ProFin__Total_Management_Fee_Rate_from_Deposits__c',
            type: 'text',
            sortable: true
        },
        {
            label: 'המלצות סוכן',
            fieldName: 'ProFin__Agent_Recommendations__c',
            type: 'text',
            editable: true,
            sortable: true
        }
    ];

    // === Sort ===
    onSortButtonClicked(event) {
        const { fieldName, sortDirection } = event.detail;
        this.sortedBy = fieldName;
        this.sortedDirection = sortDirection;
        this.applyFilterAndSort();
    }

    // === Navigate to Record ===
    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;

        switch (actionName) {
            case 'view_record':
                this[NavigationMixin.Navigate]({
                    type: 'standard__recordPage',
                    attributes: {
                        recordId: row.Id,
                        objectApiName: 'ProFin__Life_Policy__c',
                        actionName: 'view'
                    }
                });
                break;
            default:
        }
    }

    // === Search ===
    handleSearchInput(event) {
        this.searchTerm = event.target.value || '';
        this.applyFilterAndSort();
    }

    // === Filter + Sort pipeline ===
    applyFilterAndSort() {
        const term = this.normalize(this.searchTerm);
        this._allPolicies = this._allPolicies.map((policy) => ({
            ...policy,
            carrierName: policy.ProFin__Carrier__r?.Name
        }));

        // 1) filter
        let rows = this._allPolicies.filter((r) => {
            if (!term) return true;
            const valuesToMatch = [
                r.Name,
                r.ProFin__Policy_Number__c,
                r.ProFin__Agent_Recommendations__c,
                r.ProFin__Carrier__r?.Name
            ]
                .filter((v) => v !== null && v !== undefined)
                .map((v) => this.normalize(String(v)));

            return valuesToMatch.some((v) => v.includes(term));
        });

        // 2) sort (stable)
        const field = this.sortedBy;
        const dir = this.sortedDirection === 'asc' ? 1 : -1;

        const getVal = (rec) => {
            const v = rec[field];
            return v === null || v === undefined ? '' : v;
        };

        rows = [...rows].sort((a, b) => {
            let v1 = getVal(a);
            let v2 = getVal(b);

            const n1 = Number(v1),
                n2 = Number(v2);
            if (!Number.isNaN(n1) && !Number.isNaN(n2)) return (n1 - n2) * dir;

            v1 = String(v1).toLowerCase();
            v2 = String(v2).toLowerCase();
            if (v1 === v2) return 0;
            return v1 > v2 ? dir : -dir;
        });

        this.lifePolicies = rows;
        this.lifePolicies = this.lifePolicies.map((policy) => ({
            ...policy,
            carrierName: policy.ProFin__Carrier__r?.Name
        }));
    }

    normalize(s) {
        // Lowercase, trim, and strip diacritics for robust matching (works fine for English; for Hebrew this mostly keeps as-is)
        try {
            return s
                .toLowerCase()
                .normalize('NFD')
                .replace(/[\u0300-\u036f]/g, '')
                .trim();
        } catch (e) {
            return (s || '').toLowerCase().trim();
        }
    }
}