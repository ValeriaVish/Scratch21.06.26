import { LightningElement, api, wire } from 'lwc';
import getRelatedFinanceConsults from '@salesforce/apex/FinanceConsultController.getRelatedFinanceConsults';
import { NavigationMixin } from 'lightning/navigation';
import FINANCE_CONSULT_NAME from '@salesforce/label/c.Finance_Consult_Name_Label';
import FAMILY_MEMBERS_LABEL from '@salesforce/label/c.Family_Members';
import PHONE_LABEL from '@salesforce/label/c.Phone_Label';
import RELATION_TYPE_LABEL from '@salesforce/label/c.Relation_Type_Label';
import ACTION_LABEL from '@salesforce/label/c.Action';
import VIEW_LABEL from '@salesforce/label/c.View_Label';
import NO_FAMILY_MEMBERS_FOUND_LABEL from '@salesforce/label/c.No_Family_Members_Found';
import AN_ERROR_OCCURED from '@salesforce/label/c.An_error_occurred';
import SHOW_DETAILS from '@salesforce/label/c.Show_details';

const columns = [
    { label: FINANCE_CONSULT_NAME, fieldName: 'Name' },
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

export default class FinanceConsultRelatedList extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    financeConsults;
    error;
    financeConsultsIsEmpty;

    columns = columns;
    label = {
        FAMILY_MEMBERS_LABEL,
        NO_FAMILY_MEMBERS_FOUND_LABEL,
        AN_ERROR_OCCURED,
        SHOW_DETAILS
    };

    @wire(getRelatedFinanceConsults, { parentId: '$recordId' })
    wiredRelatedFinanceConsults({ error, data }) {
        if (data) {
            this.financeConsultsIsEmpty = data.length > 0 ? false : true;
            this.financeConsults = data.map((item) => ({
                Id: item.financeConsult.Id,
                Name: item.financeConsult.Name,
                Phone: item.financeConsult.ProFin__Phone__c,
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