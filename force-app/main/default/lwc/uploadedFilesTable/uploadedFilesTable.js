import { api } from 'lwc';
import { labels } from './labels';
import { LightningElementWithNavigation } from 'c/abstractComponents';
import { navigationService } from 'c/navigationService';
import { igaUploadedFilesService } from 'c/igaUploadedFilesService';
import ConfirmModal from 'c/confirmModal';

const iconNames = {
    delete: 'utility:delete',
    add: 'utility:add'
};

const rowFieldNames = {
    id: 'id',
    fileExtension: 'fileExtension',
    fileType: 'fileType',
    fileUrl: 'fileUrl',
    filePreviewUrl: 'filePreviewUrl',
    title: 'title',
    fileName: 'fileName',
    lastModifiedByUrl: 'lastModifiedByUrl',
    lastModifiedById: 'lastModifiedById',
    lastModifiedByName: 'lastModifiedByName',
    lastModifiedDate: 'lastModifiedDate',
    size: 'size',
    description: 'description'
};

const rowActions = {
    test: 'test',
    open: 'open',
    edit: 'edit',
    delete: 'delete'
};

const actionNames = igaUploadedFilesService.actionNames;

const tableSizes = {
    headerHeight: 35,
    rowHeight: 30,
    tableScrollItemsCount: 15
};

export default class UploadedFilesTable extends LightningElementWithNavigation {
    @api category = '';
    _files = [];
    tableColumns = [];
    tableRows = [];
    selectedRows = [];
    isLoading = false;

    connectedCallback() {
        this.tableColumns = this.buildTableColumns();
    }
    disconnectedCallback() {}

    @api
    get files() {
        return this._files;
    }
    set files(val) {
        this._files = val;
        this.buildTableRows(this._files);
    }

    get labels() {
        return labels;
    }
    get iconNames() {
        return iconNames;
    }

    get isMultipleFileRemoveDisabled() {
        return !this.hasSelectedRows;
    }

    get hasTableRows() {
        return this.tableRows.length > 0;
    }

    get hasSelectedRows() {
        return this.selectedRows.length > 0;
    }

    get tableStyles() {
        return this.tableRows.length > tableSizes.tableScrollItemsCount
            ? `height:${
                  tableSizes.rowHeight * tableSizes.tableScrollItemsCount +
                  tableSizes.headerHeight
              }px;`
            : '';
    }

    getDatatable() {
        return this.template.querySelector('[data-table]');
    }

    buildTableColumns() {
        const _rowActions = this.getRowActions.bind(this);

        const columns = [
            {
                label: labels.File,
                sortable: false,
                fieldName: rowFieldNames.filePreviewUrl,
                type: 'url',
                typeAttributes: {
                    label: {
                        fieldName: rowFieldNames.fileName
                    }
                },
                cellAttributes: { alignment: 'left' },
                hideDefaultActions: false,
                wrapText: false
            },

            {
                label: labels.Description,
                sortable: false,
                fieldName: rowFieldNames.description,
                type: 'text',
                typeAttributes: {},
                cellAttributes: { alignment: 'left' },
                hideDefaultActions: false,
                wrapText: false
            },

            {
                label: labels.LastModifiedDate,
                sortable: false,
                fieldName: rowFieldNames.lastModifiedDate,
                type: 'date',
                typeAttributes: {
                    day: '2-digit',
                    month: '2-digit',
                    year: 'numeric',
                    hour: '2-digit',
                    minute: '2-digit'
                },
                cellAttributes: { alignment: 'left' }
            },
            {
                type: 'action',
                typeAttributes: {
                    rowActions: _rowActions
                }
            }
        ];
        return columns;
    }

    /**
     *
     * @param {*} row
     * @param {Function} done
     */
    getRowActions(row, done) {
        return done([
            { label: labels.Open, value: rowActions.open },
            { label: labels.Edit, value: rowActions.edit },
            { label: labels.Delete, value: rowActions.delete }
        ]);
    }

    /**
     *
     * @param {any[]} rowsData
     */
    buildTableRows(rowsData) {
        //resolve needs for build urls correctly during connected callback
        Promise.resolve().then(() => {
            Promise.all(rowsData.map((item) => this.buildSingleRow(item)))
                .then((rows) => {
                    this.tableRows = rows;
                })
                .catch(() => {});
        });
    }

    /**
     *
     * @param {*} rowData
     */
    buildSingleRow(rowData) {
        const { id, lastModifiedById, title } = rowData;
        const fileName = `${title}`;

        const generateUrl = (_id) => {
            return navigationService.generateUrl(
                this,
                navigationService.buildRecordViewParams(_id)
            );
        };

        const filePreviewUrlPromise = navigationService.generateUrl(this, {
            type: navigationService.pageRefTypes.namedPage,
            attributes: {
                pageName: 'filePreview'
            },
            state: {
                selectedRecordId: id
            }
        });

        return Promise.all([
            generateUrl(id),
            generateUrl(lastModifiedById),
            filePreviewUrlPromise
        ]).then(([fileUrl, userUrl, filePreviewUrl]) => {
            return Object.assign({}, rowData, {
                [rowFieldNames.fileName]: fileName,
                [rowFieldNames.fileUrl]: fileUrl,
                [rowFieldNames.filePreviewUrl]: filePreviewUrl,
                [rowFieldNames.lastModifiedByUrl]: userUrl
            });
        });
    }

    /**
     *
     * @param {*} event
     */
    rowActionHandler(event) {
        const { detail } = event;
        const { row, action } = detail;
        switch (action.value) {
            case rowActions.edit: {
                this.editRow(row);
                break;
            }
            case rowActions.delete: {
                this.deleteRow(row);
                break;
            }
            case rowActions.open: {
                window.open(row.fileUrl, '_blank');
                break;
            }
            default: {
                /*  */
            }
        }
    }

    /**
     *
     * @param {*} event
     */
    rowSelectionHandler(event) {
        const { detail } = event;
        const { selectedRows } = detail;
        this.selectedRows = selectedRows;
    }

    addFileClickHandler() {
        this.emitAction(actionNames.addFile, {});
    }
    /**
     *
     * @param {*} row
     */
    editRow(row) {
        this.emitAction(actionNames.editFile, { file: row, fileId: row.id });
    }

    /**
     *
     * @param {*} row
     */
    deleteRow(row) {
        const fileId = row.id;
        const modalData = {
            title: labels.Confirmation,
            text: labels.DeleteFileConfirmation
        };

        ConfirmModal.open({ modalParams: modalData }).then((isConfirmed) => {
            if (!isConfirmed) {
                return;
            }
            this.isLoading = true;
            this.emitAction(actionNames.deleteFiles, { fileIds: [fileId] });
        });
    }

    multipleFileRemoveClickHandler() {
        if (!this.hasSelectedRows) {
            return;
        }

        const selectedIds = this.getIdsFromRows(this.selectedRows);

        const modalData = {
            title: labels.Confirmation,
            text: labels.DeleteMultipleFilesConfirmation
        };

        ConfirmModal.open({ modalParams: modalData }).then((isConfirmed) => {
            if (!isConfirmed) {
                return;
            }
            this.isLoading = true;
            this.emitAction(actionNames.deleteFiles, { fileIds: selectedIds });
        });
    }

    /**
     *
     * @param {string} actionName
     * @param {*} actionData
     */
    emitAction(actionName, actionData) {
        const done = () => {
            this.isLoading = false;
        };

        const detail = Object.assign(
            {
                actionName: actionName,
                category: this.category,
                done: done
            },
            actionData
        );

        this.dispatchEvent(
            new CustomEvent('action', {
                detail: detail
            })
        );
    }

    /**
     *
     * @param {any[]} rows
     * @returns {string[]}
     *
     */
    getIdsFromRows(rows) {
        return rows.map((item) => item.id);
    }
}