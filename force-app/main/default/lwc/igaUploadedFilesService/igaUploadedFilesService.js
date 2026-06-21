import { executeService } from 'c/executeService';

const actionNames = {
    addFile: 'addFile',
    deleteFiles: 'deleteFiles',
    editFile: 'editFile'
};

class IgaUploadedFilesService {
    get actionNames() {
        return actionNames;
    }

    /**
     *
     * @param {string} recordId
     * @param {string[]} categories
     */
    fetchFiles(recordId, categories) {
        const params = {
            actionName: 'init',
            recordId: recordId,
            categories: JSON.stringify(categories)
        };
        return this.request(params);
    }

    /**
     *
     * @param {string[]} fileIds
     */
    deleteFiles(fileIds) {
        const params = {
            actionName: 'delete',
            fileIds: JSON.stringify(fileIds)
        };
        return this.request(params);
    }

    /**
     *
     * @param {string} recordId
     * @param {string} category
     * @param {string} fileId
     * @param {string} description
     */
    addFile(recordId, category, fileId, description) {
        console.log('addFile', recordId, category, fileId);
        const params = {
            actionName: 'create',
            recordId: recordId,
            category: category,
            fileId: fileId,
            description: description
        };
        return this.request(params);
    }

    /**
     *
     * @param {string} fileId
     * @param {string} description
     */
    changeFileDetails(fileId, description) {
        const params = {
            actionName: 'updateDescription',
            fileId: fileId,
            description: description
        };
        return this.request(params);
    }

    /**
     * Rename a file (Title on the latest ContentVersion). Runs through
     * the server-side Elevator (without sharing) so any authenticated
     * user can rename — not only the file's owner.
     * @param {string} fileId  ContentDocumentId
     * @param {string} title   New title
     */
    changeFileTitle(fileId, title) {
        const params = {
            actionName: 'updateTitle',
            fileId: fileId,
            title: title
        };
        return this.request(params);
    }

    /**
     * Update title and description in a single round-trip.
     * @param {string} fileId
     * @param {string} title
     * @param {string} description
     */
    changeFileTitleAndDescription(fileId, title, description) {
        const params = {
            actionName: 'updateDetails',
            fileId: fileId,
            title: title,
            description: description
        };
        return this.request(params);
    }

    /**
     *
     * @param {*} params
     */
    request(params) {
        return executeService.execute('LC_FileUploadController', params);
    }
}

export const igaUploadedFilesService = new IgaUploadedFilesService();