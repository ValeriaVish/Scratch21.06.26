import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getHouseholdMembers from '@salesforce/apex/PoliciesController.getHouseholdMembers';

const COLUMNS = [
    { label: 'שם', fieldName: 'name' },
    { label: 'טלפון', fieldName: 'phone', type: 'phone' },
    { label: 'סוג קרבה', fieldName: 'relationType' },
    {
        label: 'פעולה',
        type: 'button',
        typeAttributes: {
            label: 'צפה',
            name: 'view',
            variant: 'base'
        }
    }
];

export default class HouseholdMembersList extends NavigationMixin(LightningElement) {
    @api recordId;

    members = [];
    isLoading = true;
    error;
    columns = COLUMNS;

    @wire(getHouseholdMembers, { householdId: '$recordId' })
    wiredMembers({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.members = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.members = [];
        }
    }

    get hasMembers() {
        return this.members && this.members.length > 0;
    }

    handleRowAction(event) {
        const contactId = event.detail.row.contactId;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: contactId, actionName: 'view' }
        });
    }
}