import { LightningElement, api, wire } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';
import getSessionInfo from '@salesforce/apex/SfRagAuthController.getSessionInfo';
import executeQuery from '@salesforce/apex/SfRagProxyController.executeQuery';
import describeGlobal from '@salesforce/apex/SfRagProxyController.describeGlobal';
import describeObject from '@salesforce/apex/SfRagProxyController.describeObject';
import createRecords from '@salesforce/apex/SfRagProxyController.createRecords';

export default class SfRagChat extends LightningElement {
    @api ragUrl = 'https://productive-aibot.vercel.app';
    @api recordId;
    @api objectApiName;

    iframeUrl = '';
    isLoading = true;
    errorMessage = '';
    _iframeOrigin = '';
    _recordContext = null;
    _boundHandler = null;

    // Wire: get current record data if on a record page
    @wire(getRecord, {
        recordId: '$recordId',
        layoutTypes: ['Full'],
        modes: ['View']
    })
    wiredRecord({ data }) {
        if (data) {
            this._recordContext = {
                recordId: this.recordId,
                objectApiName: data.apiName,
                fields: {}
            };
            // Extract field values
            for (const [key, field] of Object.entries(data.fields)) {
                this._recordContext.fields[key] = field.value;
            }
            // Update iframe if already loaded
            this.sendRecordContext();
        }
    }

    async connectedCallback() {
        this._boundHandler = this.handleMessage.bind(this);

        try {
            const info = await getSessionInfo();
            const baseUrl =
                this.ragUrl || 'https://productive-aibot.vercel.app';
            this._iframeOrigin = new URL(baseUrl).origin;

            const params = new URLSearchParams({
                mode: 'proxy',
                sfuser: info.userId,
                sfname: info.userName
            });

            // Pass record context in URL if available
            if (this.recordId) {
                params.set('recordId', this.recordId);
            }
            if (this.objectApiName) {
                params.set('objectType', this.objectApiName);
            }

            this.iframeUrl = `${baseUrl}?${params.toString()}`;
            this.isLoading = false;

            window.addEventListener('message', this._boundHandler);
        } catch (error) {
            this.errorMessage = error?.body?.message || 'שגיאה בטעינת המערכת';
            this.isLoading = false;
        }
    }

    disconnectedCallback() {
        if (this._boundHandler) {
            window.removeEventListener('message', this._boundHandler);
        }
    }

    // Send record context to iframe when it's ready
    sendRecordContext() {
        if (this._recordContext) {
            this.postToIframe({
                type: 'sf:recordContext',
                requestId: 'context',
                payload: this._recordContext
            });
        }
    }

    async handleMessage(event) {
        if (event.origin !== this._iframeOrigin) return;

        const { type, requestId, payload } = event.data || {};
        if (!type || !requestId) return;

        // iframe is ready — send record context
        if (type === 'sf:ready') {
            this.sendRecordContext();
            return;
        }

        let response;
        try {
            switch (type) {
                case 'sf:executeQuery':
                    response = await executeQuery({ soql: payload.soql });
                    this.postToIframe({
                        type: 'sf:queryResult',
                        requestId,
                        payload: response
                    });
                    break;

                case 'sf:describeGlobal':
                    response = await describeGlobal();
                    this.postToIframe({
                        type: 'sf:describeGlobalResult',
                        requestId,
                        payload: response
                    });
                    break;

                case 'sf:describeObject':
                    response = await describeObject({
                        objectName: payload.objectName
                    });
                    this.postToIframe({
                        type: 'sf:describeObjectResult',
                        requestId,
                        payload: response
                    });
                    break;

                case 'sf:createRecords':
                    response = await createRecords({
                        objectType: payload.objectType,
                        recordsJson: JSON.stringify(payload.records)
                    });
                    this.postToIframe({
                        type: 'sf:createRecordsResult',
                        requestId,
                        payload: response
                    });
                    break;

                default:
                    break;
            }
        } catch (error) {
            this.postToIframe({
                type: 'sf:error',
                requestId,
                payload: {
                    message:
                        error?.body?.message ||
                        error?.message ||
                        'Unknown error'
                }
            });
        }
    }

    postToIframe(data) {
        const iframe = this.template.querySelector('iframe');
        if (iframe && iframe.contentWindow) {
            iframe.contentWindow.postMessage(data, this._iframeOrigin);
        }
    }

    get iframeStyle() {
        return 'width:100%; height:100%; border:none;';
    }
}