import { LightningElement, api } from 'lwc';
import { utils } from './utils';
import * as services from './services/index';
import * as pubsub from './pubsub';
import { classUtils } from './classUtils';

const lwcGlobalService = {
    services,
    classUtils,
    pubsub,
    utils
};
window.lwcGlobalService = lwcGlobalService;

export default class GlobalService extends LightningElement {
    connectedCallback() {
        this.dispatchEvent(new CustomEvent('ready'));
    }

    @api getServices() {
        return services;
    }

    @api getAll() {
        return lwcGlobalService;
    }
}

export { utils, services, classUtils, pubsub };