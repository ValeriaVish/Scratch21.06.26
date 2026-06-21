import { LightningElement, api, track } from 'lwc';

export default class clientTopDashboard extends LightningElement {
    // API properties to pass flow API Names and Report ID from parent or page editor
    @api flowApiName1 = 'Finance_Consult_Show_Balances_by_Types';
    @api flowApiName2 = 'Finance_Consult_Show_Missing_Policies';
    @api reportDevName = 'Balances_By_Type_Per_Finance_Consult';
    @track reportId = '';
    @track reportError = '';
}