import { ClassSet } from './classUtils/ClassSet';
import { NavigationMixin } from 'lightning/navigation';

class Utils {
    ClassSet = ClassSet;

    unproxyData(data) {
        if (data === 'undefined') {
            return data;
        }
        return JSON.parse(JSON.stringify(data));
    }

    fakeRequest(params) {
        return new Promise((resolve) => {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                console.log(params);
                resolve();
            }, 1000);
        });
    }

    isObjectEmpty(obj) {
        return obj && Object.keys(obj).length === 0;
    }

    isStringEmpty(text) {
        return text ? text.trim().length === 0 : true;
    }

    isArrNotEmpty(arr) {
        return arr && arr.length > 0;
    }

    navigateToWebPage(context, page) {
        // Navigate to a URL
        context[NavigationMixin.Navigate](
            {
                type: 'standard__webPage',
                attributes: {
                    url: page
                }
            },
            false // Replaces the current page in your browser history with the URL
        );
    }

    navigateToRecordViewPage(context, id) {
        // View a custom object record.
        context[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: id,
                actionName: 'view'
            }
        });
    }

    navigateToCommunityPage(context, page, state) {
        context[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: page
            },
            state
        });
    }
}

export const utils = new Utils();