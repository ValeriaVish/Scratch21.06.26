import { loggerService } from './loggerService';
import execute from '@salesforce/apex/LC_BaseController.execute';

class ExecuteService {
    execute(controllerName, params) {
        const requestParams = {
            controllerName,
            params
        };
        return this.runControllerMethod(execute, requestParams).then((res) => {
            return this.checkResponse(res);
        });
    }

    runControllerMethod(method, requestParams) {
        const { controllerName } = requestParams;
        const logParams = {
            controllerName,
            requestParams
        };
        const now = Date.now();
        loggerService.logBlue(`REQUEST`, logParams);

        return method(requestParams).then((res) => {
            const tookTime = Date.now() - now;
            loggerService.logGreen(`RESPONSE (${tookTime}ms)`, logParams, res);
            return res;
        });
    }

    checkResponse(res) {
        if (res.isSuccess) {
            return res;
        }
        throw res;
    }
}

export const executeService = new ExecuteService();