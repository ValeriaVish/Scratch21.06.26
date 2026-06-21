// Standart Methods
import { LightningElement, wire, api, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

// Custom Methods
import getFinanceInsightsData from '@salesforce/apex/AroyaInsightsController.getFinanceInsightsData';

// labels
import YETROT_DATA_TITLE from '@salesforce/label/c.Balances';
import PORTFOLIO_AI_ANALYSIS_LABEL from '@salesforce/label/c.Portfolio_AI_Analysis';
import PLACE_HOLDER_LABEL from '@salesforce/label/c.Place_Holder_AI';

export default class summeryClientReportFinanceConsult extends NavigationMixin(
    LightningElement
) {
    @api recordId;
    @track directionClass = 'ltr'; // Default is LTR
    @track client = true;
    @track insightsDataList;
    @track labels = {
        portfolioAIAnalysisLabel: PORTFOLIO_AI_ANALYSIS_LABEL,
        yetrotTitle: YETROT_DATA_TITLE,
        placeHolder: PLACE_HOLDER_LABEL
    };
    @track error;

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

    @wire(getFinanceInsightsData, { financeId: '$recordId' })
    loadInsightsData({ error, data }) {
        if (data && data.length > 0) {
            this.insightsDataList = data;
        } else if (error) {
            console.error('Error loading client data:', error);
        }
    }
}