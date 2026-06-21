import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getHouseholdMemberPolicies from '@salesforce/apex/PoliciesController.getHouseholdMemberPolicies';

const LIFE_COLUMNS = [
    { label: 'שם פוליסה', fieldName: 'Name' },
    { label: 'סוג', fieldName: 'RecordTypeName' },
    { label: 'חברה', fieldName: 'CarrierName' },
    { label: 'מספר פוליסה', fieldName: 'Policy_Number__c' },
    { label: 'סטטוס', fieldName: 'Policy_Status__c' },
    { label: 'פרמיה', fieldName: 'Premium__c', type: 'currency' }
];

const ELEM_COLUMNS = [
    { label: 'שם פוליסה', fieldName: 'Name' },
    { label: 'חברה', fieldName: 'InsuranceCompanyName' },
    { label: 'מספר פוליסה', fieldName: 'Policy_Number__c' },
    { label: 'סטטוס', fieldName: 'Status__c' },
    { label: 'פרמיה', fieldName: 'Premium_Amount__c', type: 'currency' }
];

export default class HouseholdPoliciesList extends NavigationMixin(LightningElement) {
    @api recordId;

    members = [];
    isLoading = true;
    error;

    lifeColumns = LIFE_COLUMNS;
    elemColumns = ELEM_COLUMNS;

    @wire(getHouseholdMemberPolicies, { householdId: '$recordId' })
    wiredMembers({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.members = data.map((m) => ({
                ...m,
                hasLife: m.lifePolicies && m.lifePolicies.length > 0,
                hasElem: m.elemPolicies && m.elemPolicies.length > 0,
                hasAny: (m.lifePolicies?.length || 0) + (m.elemPolicies?.length || 0) > 0,
                noPolicies: (m.lifePolicies?.length || 0) + (m.elemPolicies?.length || 0) === 0,
                lifePolicies: (m.lifePolicies || []).map((lp) => ({
                    ...lp,
                    RecordTypeName: lp.RecordType?.Name,
                    CarrierName: lp.Carrier__r?.Name
                })),
                elemPolicies: (m.elemPolicies || []).map((ep) => ({
                    ...ep,
                    InsuranceCompanyName: ep.Insurance_Company__r?.Name
                }))
            }));
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.members = [];
        }
    }

    get hasMembers() {
        return this.members && this.members.length > 0;
    }

    handleContactClick(event) {
        const contactId = event.currentTarget.dataset.id;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: contactId, actionName: 'view' }
        });
    }
}