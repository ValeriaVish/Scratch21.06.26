//@ts-check
import execute from '@salesforce/apex/LC_BaseController.execute';

import { appConfig } from 'c/appConfig';
import { utils } from 'c/utils';
import { loggerService } from 'c/loggerService';

// const execute = (params) => {
//   return Promise.resolve();
// };

/**
 * @callback ControllerMethod
 * @param {...any} params
 * @returns {Promise}
 */

class ExecuteService {
    showLogs = appConfig.isDevelopment;

    enableLogs() {
        this.showLogs = true;
    }

    disableLogs() {
        this.showLogs = false;
    }
    /**
     *
     * @param {string} controllerName
     * @param {*} params
     * @returns {Promise}
     */
    execute(controllerName, params) {
        const requestParams = utils.unproxyData({
            controllerName,
            params
        });
        return this.runControllerMethod(execute, requestParams).then((res) => {
            return this.checkResponse(res);
        });
    }
    /**
     *
     * @param {string} controllerName
     * @param {*} params
     * @returns {Promise}
     */
    fakeExecute(controllerName, params) {
        const requestParams = utils.unproxyData({
            controllerName,
            params
        });

        const logParams = {
            controllerName,
            requestParams
        };
        const now = Date.now();
        this.logOrange(`FAKE REQUEST`, logParams);

        return utils.timeout(1000).then(() => {
            const tookTime = Date.now() - now;
            this.logOrange(`FAKE RESPONSE (${tookTime}ms)`, logParams, {});
        });
    }
    /**
     *
     * @param {ControllerMethod} method
     * @param {*} requestParams
     * @returns {Promise}
     */
    runControllerMethod(method, requestParams) {
        const { controllerName } = requestParams;
        const logParams = {
            controllerName,
            requestParams
        };
        const now = Date.now();
        this.logBlue(`REQUEST`, logParams);

        return method(requestParams).then((res) => {
            const tookTime = Date.now() - now;
            this.logGreen(`RESPONSE (${tookTime}ms)`, logParams, res);
            return res;
        });
    }
    /**
     *
     * @param {*} res
     */
    checkResponse(res) {
        if (res.isSuccess) {
            return res.responseObj;
        }
        throw res;
    }
    /**
     *
     * @param {string} logName
     * @param  {...any} args
     */
    logGreen(logName, ...args) {
        const styles = this.buildLogTitleStyles('green');
        this.colorLog(logName, styles, ...args);
    }
    /**
     *
     * @param {string} logName
     * @param  {...any} args
     */
    logBlue(logName, ...args) {
        const styles = this.buildLogTitleStyles('blue');
        this.colorLog(logName, styles, ...args);
    }
    /**
     *
     * @param {string} logName
     * @param  {...any} args
     */
    logOrange(logName, ...args) {
        const styles = this.buildLogTitleStyles('orange');
        this.colorLog(logName, styles, ...args);
    }
    /**
     *
     * @param {string} logName
     * @param {string} styles
     * @param  {...any} args
     */
    colorLog(logName, styles, ...args) {
        this.log(`%c ${logName} `, styles, ...args);
    }
    /**
     *
     * @param  {...any} args
     */
    log(...args) {
        if (!this.showLogs) {
            return;
        }
        loggerService.log(...args);
    }
    /**
     *
     * @param {string} bgColor
     * @param {string} color
     * @returns {string}
     */
    buildLogTitleStyles(bgColor = 'blue', color = 'white') {
        return `background: ${bgColor}; color: ${color};font-weight:bold;border-radius:4px`;
    }
}

export const executeService = new ExecuteService();