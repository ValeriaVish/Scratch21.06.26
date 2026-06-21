global without sharing class LC_BaseController {
    public static final String ACTION_NAME = 'actionName';

    public LC_BaseController(ApexPages.StandardController cntrl) {
    }

    public LC_BaseController() {
    }

    @AuraEnabled
    public static Response execute(
        String controllerName,
        Map<String, Object> params
    ) {
        return LC_BaseController.executeAction(controllerName, params);
    }

    @RemoteAction
    global static Response executeVF(
        String controllerName,
        Map<String, Object> params
    ) {
        return LC_BaseController.executeAction(controllerName, params);
    }

    webService static String executeJsButton(
        String controllerName,
        String params
    ) {
        system.debug('String params ' + params);
        return JSON.serialize(
            LC_BaseController.executeAction(
                controllerName,
                (Map<String, Object>) JSON.deserializeUntyped(params)
            )
        );
    }

    public static Response executeAction(
        String controllerName,
        Map<String, Object> params
    ) {
        try {
            System.Type type = Type.forName(controllerName);
            if (type == null) {
                throw new LC_BaseControllerException(
                    controllerName + ' isn\'t a valid controller name.'
                );
            }
            Object instance = type.newInstance();

            Boolean isRegularController = instance instanceof ILCController;
            Boolean isKavkomController = instance instanceof kavkom_ILCController;

            if (!isRegularController && !isKavkomController) {
                throw new LC_BaseControllerException(
                    controllerName + ' isn\'t an instance of the interface.'
                );
            }

            if (isRegularController) {
                System.debug('params ' + params);
                ILCController executer = (ILCController) instance;
                return executer.executeAction(params);
            } else {
                kavkom_ILCController executer = (kavkom_ILCController) instance;
                return executer.executeAction(
                    (String) params.get(ACTION_NAME),
                    params
                );
            }
        } catch (Exception e) {
            System.debug(
                'Error on line :' +
                    e.getLineNumber() +
                    ' stack trace ' +
                    e.getStackTraceString() +
                    ' message ' +
                    e.getMessage()
            );
            return new Response(e);
        }
    }

    public class LC_BaseControllerException extends Exception {
    }
}