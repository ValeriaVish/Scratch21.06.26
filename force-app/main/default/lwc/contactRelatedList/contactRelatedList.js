import { LightningElement, api, wire } from 'lwc';
import getRelatedContacts from '@salesforce/apex/ContactController.getRelatedContacts';
import { NavigationMixin } from 'lightning/navigation';
import CONTACT_NAME_LABEL from '@salesforce/label/c.Contact_Name_Label';
import FAMILY_MEMBERS_LABEL from '@salesforce/label/c.Family_Members';
import PHONE_LABEL from '@salesforce/label/c.Phone_Label';
import RELATION_TYPE_LABEL from '@salesforce/label/c.Relation_Type_Label';
import ACTION_LABEL from '@salesforce/label/c.Action';
import VIEW_LABEL from '@salesforce/label/c.View_Label';
import NO_FAMILY_MEMBERS_FOUND_LABEL from '@salesforce/label/c.No_Family_Members_Found';
import AN_ERROR_OCCURED from '@salesforce/label/c.An_error_occurred';
import SHOW_DETAILS from '@salesforce/label/c.Show_details';

const columns = [
    { label: CONTACT_NAME_LABEL, fieldName: 'Name' },
    { label: PHONE_LABEL, fieldName: 'Phone' },
    { label: RELATION_TYPE_LABEL, fieldName: 'relationType' },
    {
        label: ACTION_LABEL,
        type: 'button',
        typeAttributes: {
            label: VIEW_LABEL,
            name: 'view',
            title: 'View',
            disabled: false,
            value: 'view',
            iconPosition: 'center'
        }
    }
];

export default class ContactRelatedList extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    contacts;
    error;
    contactsIsEmpty;

    columns = columns;
    label = {
        FAMILY_MEMBERS_LABEL,
        NO_FAMILY_MEMBERS_FOUND_LABEL,
        AN_ERROR_OCCURED,
        SHOW_DETAILS
    };
    @wire(getRelatedContacts, { parentId: '$recordId' })
    wiredRelatedContacts({ error, data }) {
        if (data) {
            this.contactsIsEmpty = data.length > 0 ? false : true;
            this.contacts = data.map((item) => ({
                Id: item.contact.Id,
                Name: item.contact.Name,
                Phone: item.contact.Phone,
                relationType: item.relationType
            }));
            this.error = undefined;
        } else if (error) {
            this.financeConsults = undefined;
            this.error = error;
        }
    }

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        if (actionName === 'view') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: row.Id,
                    actionName: 'view'
                }
            });
        }
    }
}