import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccounts from '@salesforce/apex/AccountController.getAccounts';
import searchAccounts from '@salesforce/apex/AccountController.searchAccounts';
import mergeAccount from '@salesforce/apex/AccountController.mergeAccount';
import SELECT_THE_ACCOUNTS_TO_MERGE_LABEL from '@salesforce/label/c.Select_the_accounts_to_merge';
import ENTER_ACCOUNT_TO_SEARCH_LABEL from '@salesforce/label/c.Enter_Account_To_Search';
import ACCOUNT_NAME from '@salesforce/label/c.Account_Name';
import ACTION_LABEL from '@salesforce/label/c.Action';
import MERGE_LABEL from '@salesforce/label/c.Merge';
import SEARCH_LABEL from '@salesforce/label/c.Search';
import NO_ACCOUNT_FOUND_LABEL from '@salesforce/label/c.No_Account_Found';
import AN_ERROR_OCCURED from '@salesforce/label/c.An_error_occurred';
import SHOW_DETAILS from '@salesforce/label/c.Show_details';
import SUCCESS from '@salesforce/label/c.Success';
import FAILED from '@salesforce/label/c.Failed';
import ACCOUNT_MERGED_SUCCESSFULLY from '@salesforce/label/c.Account_merged_successfully';
import ACCOUNT_MERGE_FAILED from '@salesforce/label/c.Account_merge_failed';

export default class MergeHouseholdAccounts extends LightningElement {
    @api recordId;
    accounts;
    error;
    searchTerm;
    accountsIsEmpty;

    label = {
        SELECT_THE_ACCOUNTS_TO_MERGE_LABEL,
        ENTER_ACCOUNT_TO_SEARCH_LABEL,
        ACCOUNT_NAME,
        ACTION_LABEL,
        MERGE_LABEL,
        SEARCH_LABEL,
        NO_ACCOUNT_FOUND_LABEL,
        AN_ERROR_OCCURED,
        SHOW_DETAILS,
        SUCCESS,
        FAILED,
        ACCOUNT_MERGED_SUCCESSFULLY,
        ACCOUNT_MERGE_FAILED
    };

    @wire(getAccounts, { mainAccountId: '$recordId' })
    wiredAccounts({ error, data }) {
        if (data) {
            this.accounts = data;
            this.accountsIsEmpty = this.accounts.length > 0 ? false : true;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.data = undefined;
        }
    }

    handleSearchInputChange(event) {
        this.searchTerm = event.target.value;
    }

    handleSearchBtn(event) {
        event.preventDefault();
        searchAccounts({
            searchTerm: this.searchTerm,
            mainAccountId: this.recordId
        }).then((response) => {
            this.accounts = response;
        });
    }

    handleMerge(event) {
        mergeAccount({
            mainAccountId: this.recordId,
            accountToBeMergedId: event.detail
        })
            .then(() => {
                this.showNotification(
                    this.label.SUCCESS,
                    this.label.ACCOUNT_MERGED_SUCCESSFULLY,
                    'success'
                );
                this.accounts = this.accounts.filter(
                    (account) => account.Id !== event.detail
                );
                this.accountsIsEmpty = this.accounts.length > 0 ? false : true;
            })
            .catch((error) => {
                this.error = error;
                this.showNotification(
                    this.label.FAILED,
                    this.label.ACCOUNT_MERGE_FAILED,
                    'error'
                );
            });
    }

    showNotification(title, message, variant) {
        const evt = new ShowToastEvent({
            title,
            message,
            variant
        });
        this.dispatchEvent(evt);
    }
}