import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { encodeDefaultFieldValues } from 'lightning/pageReferenceUtils';
import ADD_FAMILY_MEMBER_BUTTON_LABEL from '@salesforce/label/c.Add_a_Family_Member_Button_Label';

export default class CreateRelatedFamilyMemberRecordButton extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    @api objectName;

    ADD_FAMILY_MEMBER_BUTTON_LABEL = ADD_FAMILY_MEMBER_BUTTON_LABEL;

    handleClick() {
        let defaultValues;

        if (this.objectName === 'Contact') {
            defaultValues = encodeDefaultFieldValues({
                ProFin__Client__c: this.recordId
            });
        } else if (this.objectName === 'Finance Consult') {
            defaultValues = encodeDefaultFieldValues({
                ProFin__Lead__c: this.recordId
            });
        }

        if (defaultValues) {
            this[NavigationMixin.Navigate]({
                type: 'standard__objectPage',
                attributes: {
                    objectApiName: 'ProFin__Family_Member__c', // API name of the object to create
                    actionName: 'new'
                },
                state: {
                    nooverride: '1',
                    defaultFieldValues: defaultValues
                }
            });
        }
    }
}