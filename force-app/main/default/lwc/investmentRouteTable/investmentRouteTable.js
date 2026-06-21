import { LightningElement, api, track, wire } from 'lwc';
import getAggregatedRoutes from '@salesforce/apex/PoliciesController.getAggregatedRoutes';

export default class InvestmentRouteList extends LightningElement {
    @api recordId;
    @track routes = [];
    @track columns = [];
    @track customLabels = {};
    isHebrew;
    isMainLoading = true;
    error;

    connectedCallback() {
        this.setDirectionBasedOnLang();
        this.customLabels = {
            tableTitle: !this.isHebrew
                ? 'Aggregated Investment Routes'
                : 'מסלולים לפי קוד מסלול'
        };
        this.columns = [
            {
                label: !this.isHebrew ? 'Investment Route Name' : 'שם המסלול',
                fieldName: 'routeName',
                type: 'text'
            },
            {
                label: !this.isHebrew ? 'Plan Code' : 'קוד מסלול',
                fieldName: 'investmentPlanCode',
                type: 'text'
            },
            {
                label: !this.isHebrew
                    ? 'Total Percentage Deposit'
                    : 'אחוז הפקדה שוטפת',
                fieldName: 'totalPercentage',
                type: 'percent',
                cellAttributes: { alignment: !this.isHebrew ? 'left' : 'right' }
            },
            {
                label: !this.isHebrew
                    ? 'Total Amount'
                    : 'סך חיסכון צבור במסלול',
                fieldName: 'totalAmount',
                type: 'currency',
                cellAttributes: { alignment: !this.isHebrew ? 'left' : 'right' }
            },
            {
                label: !this.isHebrew
                    ? 'Percentage From Policy Total Accumulation'
                    : 'אחוז סכום צבור מהחיסכון במוצר',
                fieldName: 'computedPercentageFromTotal',
                type: 'percent',
                cellAttributes: { alignment: !this.isHebrew ? 'left' : 'right' }
            }
        ];
    }

    setDirectionBasedOnLang() {
        const userLang = document.documentElement.getAttribute('lang');
        this.directionClass = ['ar', 'he'].includes(userLang.substring(0, 2))
            ? 'rtl'
            : 'ltr';
        this.isHebrew = this.directionClass === 'rtl' ? true : false;
    }

    @wire(getAggregatedRoutes, { policyId: '$recordId' })
    wiredRoutes({ data, error }) {
        if (data) {
            this.routes = data;
            console.log('this.routes: ', JSON.stringify(this.routes, null, 2));
            this.error = undefined;
            if (this.routes.length) {
                this.isMainLoading = false;
            }
        } else if (error) {
            this.error = Array.isArray(error.body)
                ? error.body.map((e) => e.message).join(', ')
                : error.body.message;
            this.routes = [];
        }
    }
}