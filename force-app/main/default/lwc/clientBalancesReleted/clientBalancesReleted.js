// Standart Methods
import { LightningElement, wire, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getObjectInfo } from 'lightning/uiObjectInfoApi';

// Custom Methods
import getYetrotData from '@salesforce/apex/AroyaYetrotController.getYetrotData';

// objects
import YETROT_OBJECT from '@salesforce/schema/AroyaBalance__c';

// fields schema
import TOTAL_FIELD from '@salesforce/schema/AroyaBalance__c.Total_Cur__c';
import ADVANCED_STUDY_FIELD from '@salesforce/schema/AroyaBalance__c.Advanced_Study_Cur__c';
import PROVIDENT_FUNDS_FIELD from '@salesforce/schema/AroyaBalance__c.Provident_Funds_Cur__c';
import INSURANCE_FIELD from '@salesforce/schema/AroyaBalance__c.Insurance_Cur__c';
import PENSION_FIELD from '@salesforce/schema/AroyaBalance__c.Pension_Cur__c';
import PRAT_FIELD from '@salesforce/schema/AroyaBalance__c.Prat_Cur__c';
import WIDOWER_FIELD from '@salesforce/schema/AroyaBalance__c.Widower_Cur__c';
import LIFE_FIELD from '@salesforce/schema/AroyaBalance__c.Life_Cur__c';
import WORK_ABILITY_FIELD from '@salesforce/schema/AroyaBalance__c.Work_Ability_Cur__c';
import MORTGAGE_FIELD from '@salesforce/schema/AroyaBalance__c.Mortgage_Cur__c';
import CAPITAL_ACCUMULATION_FORECAST_WITHOUT_FIELD from '@salesforce/schema/AroyaBalance__c.Capital_Accumulation_Foreca_Wiout_Pr_Cur__c';
import CUMULATIVE_FORECAST_WITH_PREMIUM_FIELD from '@salesforce/schema/AroyaBalance__c.Cumulative_Forecast_With_Premium_Cur__c';
import TOTAL_ACCUMULATION_FIELD from '@salesforce/schema/AroyaBalance__c.Total_Accumulation_Cur__c';
import CHILD_FIELD from '@salesforce/schema/AroyaBalance__c.Child_Cur__c';
import OLD_AGE_FIELD from '@salesforce/schema/AroyaBalance__c.Old_Age_Cur__c';
import MOBILITY_OPPORTUNITY_FIELD from '@salesforce/schema/AroyaBalance__c.Mobility_Opportunity_Cur__c';
import ACCUMULATION_FIELD from '@salesforce/schema/AroyaBalance__c.Accumulation_Cur__c';

// labels
import YETROT_DATA_TITLE from '@salesforce/label/c.Balances';
import TOTAL_BALANCE_LABEL from '@salesforce/label/c.Total_Balance';
import PLACE_HOLDER_TITLE_LABEL from '@salesforce/label/c.Place_Holder_Title_Balance';
import PLACE_HOLDER_LABEL from '@salesforce/label/c.Place_Holder_Balance';

export default class summeryClientBalancesReleted extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    @track client = true;
    @track directionClass = 'ltr'; // Default is LTR
    @track yetra;
    @track labels = {
        yetrotTitle: YETROT_DATA_TITLE,
        totalBalanceLabel: TOTAL_BALANCE_LABEL,
        placeHolderTitle: PLACE_HOLDER_TITLE_LABEL,
        placeHolder: PLACE_HOLDER_LABEL
    };
    @track balancesLabels = {};

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant // 'error', 'success', 'warning', 'info' are available
        });
        this.dispatchEvent(event);
    }

    connectedCallback() {
        this.setDirectionBasedOnLang();
    }

    setDirectionBasedOnLang() {
        const userLang = document.documentElement.getAttribute('lang');
        // Assuming languages like 'ar', 'he' (Arabic, Hebrew) should be rtl
        this.directionClass = ['ar', 'he'].includes(userLang.substring(0, 2))
            ? 'rtl'
            : 'ltr';
    }
    @wire(getObjectInfo, { objectApiName: YETROT_OBJECT })
    balancesLabelsobjectInfo({ error, data }) {
        if (data) {
            // Store field labels
            this.balancesLabels = {
                totalLabel: data.fields[TOTAL_FIELD.fieldApiName]?.label,
                advancedStudyLabel:
                    data?.fields[ADVANCED_STUDY_FIELD.fieldApiName]?.label,
                providentFundsLabel:
                    data.fields[PROVIDENT_FUNDS_FIELD.fieldApiName]?.label,
                insuranceLabel:
                    data.fields[INSURANCE_FIELD.fieldApiName]?.label,
                pensionLabel: data.fields[PENSION_FIELD.fieldApiName]?.label,
                pratLabel: data.fields[PRAT_FIELD.fieldApiName]?.label,
                widowerLabel: data.fields[WIDOWER_FIELD.fieldApiName]?.label,
                lifeLabel: data.fields[LIFE_FIELD.fieldApiName]?.label,
                workAbilityLabel:
                    data.fields[WORK_ABILITY_FIELD.fieldApiName]?.label,
                mortgageLabel: data.fields[MORTGAGE_FIELD.fieldApiName]?.label,
                capitalAccumulationForcastWithoutLabel:
                    data.fields[
                        CAPITAL_ACCUMULATION_FORECAST_WITHOUT_FIELD.fieldApiName
                    ]?.label,
                cumulativeForcastWithPremiumLabel:
                    data.fields[
                        CUMULATIVE_FORECAST_WITH_PREMIUM_FIELD.fieldApiName
                    ]?.label,
                totalAccumulationLabel:
                    data.fields[TOTAL_ACCUMULATION_FIELD.fieldApiName]?.label,
                childLabel: data.fields[CHILD_FIELD.fieldApiName]?.label,
                oldAgeLabel: data.fields[OLD_AGE_FIELD.fieldApiName]?.label,
                mobilityOpportunityLabel:
                    data.fields[MOBILITY_OPPORTUNITY_FIELD.fieldApiName]?.label,
                accumulationLabel:
                    data.fields[ACCUMULATION_FIELD.fieldApiName]?.label
                // Add more labels as needed
            };
        } else if (error) {
            this.error = error;
        }
    }

    @wire(getYetrotData, { contactId: '$recordId' })
    loadYetrotData({ error, data }) {
        if (data && data.length > 0) {
            this.yetra = data[0];
            console.log('client data:', JSON.stringify(this.yetra));
        } else if (error) {
            console.error('Error loading client data:', error);
        }
    }
}