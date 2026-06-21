//@ts-check
import { api } from 'lwc';
// @ts-ignore
import LightningDatatable from 'lightning/datatable';

/**
 * @typedef {Object} CustomType
 * @property {any} template
 * @property {boolean} [standardCellLayout]
 * @property {string[]} [typeAttributes]
 *
 */

/**
 *@typedef {Object.<string,CustomType>} CustomTypesMap
 */

const customCellTypes = {
    omniWorkType: {
        name: 'omniWorkType',
        typeAttributesMap: {
            rowId: 'rowId',
            workType: 'workType'
        }
    },
    omniWorkStatus: {
        name: 'omniWorkStatus',
        typeAttributesMap: {
            rowId: 'rowId',
            workStatus: 'workStatus'
        }
    },
    omniWorkTimeOpened: {
        name: 'omniWorkTimeOpened',
        typeAttributesMap: {}
    }
};

/**
 *
 * @param {Object} objMap
 */

export default class NcDatatable extends LightningDatatable {
    /**
     * @type {CustomTypesMap}
     */
    static customTypes = {
        /* omniWorkType: {
      template: omniWorkType,
      standardCellLayout: true,
      typeAttributes: typeAttributesMapToArray(
        customCellTypes.omniWorkType.typeAttributesMap
      )
    },
    omniWorkStatus: {
      template: omniWorkStatus,
      standardCellLayout: true,
      typeAttributes: typeAttributesMapToArray(
        customCellTypes.omniWorkStatus.typeAttributesMap
      )
    },
    omniWorkTimeOpened: {
      template: omniWorkTimeOpened,
      standardCellLayout: true,
      typeAttributes: typeAttributesMapToArray(
        customCellTypes.omniWorkTimeOpened.typeAttributesMap
      )
    } */
    };
    _isRendered = false;

    connectedCallback() {
        super.connectedCallback();
    }

    renderedCallback() {
        super.renderedCallback();
        if (this._isRendered) {
            return;
        }
        this._isRendered = true;
        // const viewportEl = this.getViewport();
        // viewportEl.addEventListener('scroll', (event) => {
        //   console.log({
        //     event: event,
        //     target: event.target,
        //     scrollHeight: viewportEl.clientHeight,
        //     scrollTop: viewportEl.scrollTop,
        //     trs: [...this.getTableRows()]
        //   });
        // });
    }

    disconnectedCallback() {
        super.disconnectedCallback();
    }

    getViewport() {
        // @ts-ignore
        return this.template.querySelector('.slds-scrollable_y');
    }

    getTableRows() {
        // @ts-ignore
        return this.template.querySelectorAll('tbody tr');
    }

    @api ping() {
        console.log('pong');
    }

    @api dispatchResizeEvent() {
        // @ts-ignore
        this.fireOnResize(false);
    }
}

export { customCellTypes };