import { LightningElement, api, track } from 'lwc';
import getFilesForRecord from '@salesforce/apex/FlowFileUploadController.getFilesForRecord';
import deleteFile from '@salesforce/apex/FlowFileUploadController.deleteFile';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LABEL_VALIDATE_FILES from '@salesforce/label/c.FlowFileUpload_ValidateFiles';
import LABEL_NO_DOCUMENTS from '@salesforce/label/c.FlowFileUpload_NoDocumentsFound';
import LABEL_UPLOADED_DOCS from '@salesforce/label/c.FlowFileUpload_UploadedDocuments';

export default class FlowFileUploadListView extends LightningElement {
    @api recordId;
    @api title = LABEL_UPLOADED_DOCS;
    @api showDeleteButton = false; // Initialize to false (LWC best practice), default is set to true in meta.xml
    @api refreshButtonLabel = LABEL_VALIDATE_FILES;
    @api flowStartTime; // DateTime to filter files uploaded after this time

    @track files = [];
    isLoading = false;

    connectedCallback() {
        this.loadFiles();
    }

    get hasFiles() {
        return this.files && this.files.length > 0;
    }

    get noDocumentsMessage() {
        return LABEL_NO_DOCUMENTS;
    }

    get columns() {
        const cols = [
            {
                label: 'File Name',
                fieldName: 'title',
                type: 'text',
                wrapText: true
            },
            {
                label: 'Extension',
                fieldName: 'fileExtension',
                type: 'text',
                fixedWidth: 100
            },
            {
                label: 'Size',
                fieldName: 'formattedSize',
                type: 'text',
                fixedWidth: 100
            },
            {
                label: 'Uploaded',
                fieldName: 'createdDate',
                type: 'date',
                typeAttributes: {
                    year: 'numeric',
                    month: '2-digit',
                    day: '2-digit',
                    hour: '2-digit',
                    minute: '2-digit'
                }
            }
        ];

        if (this.showDeleteButton) {
            cols.push({
                type: 'button-icon',
                typeAttributes: {
                    iconName: 'utility:delete',
                    name: 'delete',
                    title: 'Delete',
                    variant: 'bare',
                    alternativeText: 'Delete'
                },
                fixedWidth: 50
            });
        }
        return cols;
    }

    async loadFiles() {
        if (!this.recordId) return;

        this.isLoading = true;
        try {
            const params = { recordId: this.recordId };
            if (this.flowStartTime) {
                params.flowStartTime = this.flowStartTime;
            }
            const result = await getFilesForRecord(params);
            this.files = result.map((file) => ({
                ...file,
                formattedSize: this.formatBytes(file.contentSize)
            }));
        } catch (error) {
            this.showToast(
                'Error',
                'Error loading files: ' + this.reduceErrors(error),
                'error'
            );
        } finally {
            this.isLoading = false;
        }
    }

    handleRefresh() {
        this.loadFiles();
    }

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;

        if (actionName === 'delete') {
            this.handleDelete(row.contentDocumentId);
        }
    }

    async handleDelete(contentDocumentId) {
        // No confirmation modal as per user request
        this.isLoading = true;
        try {
            await deleteFile({ contentDocumentId: contentDocumentId });
            this.showToast('Success', 'File deleted successfully', 'success');
            await this.loadFiles(); // Refresh list after delete
        } catch (error) {
            this.showToast(
                'Error',
                'Error deleting file: ' + this.reduceErrors(error),
                'error'
            );
            this.isLoading = false;
        }
    }

    formatBytes(bytes, decimals = 2) {
        if (bytes === 0) return '0 Bytes';
        const k = 1024;
        const dm = decimals < 0 ? 0 : decimals;
        const sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB', 'PB', 'EB', 'ZB', 'YB'];
        const i = Math.floor(Math.log(bytes) / Math.log(k));
        return (
            parseFloat((bytes / Math.pow(k, i)).toFixed(dm)) + ' ' + sizes[i]
        );
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant
            })
        );
    }

    reduceErrors(errors) {
        if (!errors) return 'Unknown error';
        if (Array.isArray(errors)) {
            return errors.map((e) => this.reduceErrors(e)).join(', ');
        }
        return (errors.body && errors.body.message) || errors.message || errors;
    }
}