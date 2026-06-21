import { LightningElement, api, track } from 'lwc';
import { labels } from './labels';
import { igaUploadedFilesService } from 'c/igaUploadedFilesService';
import { errorsService } from 'c/errorsService';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { idGeneratorService } from 'c/idGeneratorService';
import { ClassSet } from 'c/utils';
import UploadFileModal from 'c/uploadFileModal';
import EditUploadedFileDetailsModal from 'c/editUploadedFileDetailsModal';

const actionNames = igaUploadedFilesService.actionNames;

export default class UploadedFiles extends LightningElement {
    @api recordId = '';
    @track _categories = [];
    @track fileCategories = [];
    isLoading = false;
    /**
     * @type {string[]}
     */
    activeAccordionSections = [];

    connectedCallback() {
        this.activeAccordionSections = this._categories.slice();
        this.fetchFiles();
    }

    disconnectedCallback() {}

    get labels() {
        return labels;
    }

    @api
    get categories() {
        return this._categories;
    }
    set categories(val) {
        if (typeof val === 'string') {
            this._categories = val
                // @ts-ignore
                .split(',')
                .map((item) => item.trim())
                .filter((item) => !!item);
        } else {
            this._categories = [];
        }
    }

    get hasFileCategories() {
        return this.fileCategories.length > 0;
    }

    /**
     *
     * @param {string[]} filesMap
     */
    buildFileCategories(filesMap) {
        return this.categories.map((categoryName) => {
            const files = filesMap[categoryName] || [];

            return {
                key: idGeneratorService.guid(),
                label: categoryName,
                value: categoryName,
                files: filesMap[categoryName] || [],
                filesCount: files.length,
                isOpen: false,
                filesCountClassName: this.buildFilesCountClassName(files.length)
            };
        });
    }

    /**
     *
     * @param {number} number
     */
    buildFilesCountClassName(number) {
        return new ClassSet('files-count')
            .add({
                'files-count_green': number > 0,
                'files-count_red': number === 0
            })
            .toString();
    }

    /**
     *
     * @param {*} category
     */
    updateCategory(category) {
        const filesCount = category.files.length;
        category.filesCount = filesCount;
        category.filesCountClassName =
            this.buildFilesCountClassName(filesCount);
        return category;
    }

    fetchFiles() {
        this.isLoading = true;
        igaUploadedFilesService
            .fetchFiles(this.recordId, this.categories)
            .then((filesMap) => {
                this.isLoading = false;
                this.fileCategories = this.buildFileCategories(filesMap);
            })
            .catch((err) => {
                this.isLoading = false;
                const errMessage = errorsService.buildServerErrorsString(err);
                this.showToast('error', 'שגיאה', errMessage);
            });
    }

    /**
     *
     * @param {*} event
     */
    sectionToggleHandler(event) {
        const { detail } = event;
        const { name, isOpen } = detail;
        const filesCategory = this.findFilesCategoryByName(name);
        if (!filesCategory) {
            return;
        }
        filesCategory.isOpen = isOpen;
    }

    /**
     *
     * @param {*} event
     */
    tableActionHandler(event) {
        const actionData = event.detail;

        switch (actionData.actionName) {
            case actionNames.deleteFiles: {
                this.deleteFilesActionHandler(actionData);
                break;
            }
            case actionNames.addFile: {
                this.addFileActionHandler(actionData);
                break;
            }
            case actionNames.editFile: {
                this.editFileActionHandler(actionData);
                break;
            }
            default: {
                /*  */
            }
        }
    }

    /**
     *
     * @param {*} actionData
     */
    addFileActionHandler(actionData) {
        const { category } = actionData;
        UploadFileModal.open({
            size: 'medium',
            recordId: this.recordId,
            category: category
        }).then((result) => {
            if (!result) {
                return;
            }
            console.log('category', category);
            const filesCategory = this.findFilesCategoryByName(category);
            console.log('filesCategory', JSON.stringify(filesCategory));
            filesCategory.files = [...filesCategory.files, result];
            this.updateCategory(filesCategory);
            this.showToast('success', 'הצלחה', this.labels.FileAdded);
        });
    }

    /**
     *
     * @param {*} actionData
     */
    editFileActionHandler(actionData) {
        const { category, file } = actionData;

        EditUploadedFileDetailsModal.open({
            modalParams: {
                recordId: this.recordId,
                category: category,
                file: file
            }
        }).then((updatedFile) => {
            if (!updatedFile) {
                return;
            }
            const filesCategory = this.findFilesCategoryByName(category);
            const fileIndex = filesCategory.files.findIndex(
                (item) => item.id === updatedFile.id
            );
            if (fileIndex >= 0) {
                const files = filesCategory.files.slice();
                files[fileIndex] = updatedFile;
                filesCategory.files = files;
                this.updateCategory(filesCategory);
            }
            this.showToast('success', 'הצלחה', this.labels.FileDetailsChanged);
        });
    }

    /**
     *
     * @param {*} actionData
     */
    deleteFilesActionHandler(actionData) {
        const { category, fileIds, done } = actionData;

        const fileIdsMap = fileIds.reduce((acc, fileId) => {
            acc[fileId] = true;
            return acc;
        }, {});

        const filesCategory = this.findFilesCategoryByName(category);

        const { files } = filesCategory;

        igaUploadedFilesService
            .deleteFiles(fileIds)
            .then(() => {
                done();
                filesCategory.files = files.filter(
                    (file) => !fileIdsMap[file.id]
                );
                this.updateCategory(filesCategory);
                this.showToast(
                    'success',
                    'הצלחה',
                    fileIds.length === 1
                        ? labels.FileDeleted
                        : labels.FilesDeleted
                );
            })
            .catch((err) => {
                done();
                const errMessage = errorsService.buildServerErrorsString(err);
                this.showToast('error', 'שגיאה', errMessage);
            });
    }

    /**
     *
     * @param {string} categoryName
     */
    findFilesCategoryByName(categoryName) {
        console.log('this.fileCategories', JSON.stringify(this.fileCategories));
        return this.fileCategories.find((item) => item.value === categoryName);
    }

    expandAllClickHandler() {
        this.fileCategories.forEach((item) => {
            item.isOpen = true;
        });
    }

    collapseAllClickHandler() {
        this.fileCategories.forEach((item) => {
            item.isOpen = false;
        });
    }

    showToast(variant, title, message) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
}