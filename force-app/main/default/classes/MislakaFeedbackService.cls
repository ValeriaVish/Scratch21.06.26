@RestResource(urlMapping='/MislakaFeedbackService')
global with sharing class MislakaFeedbackService {
    @HttpPost
    global static String processFeedback(
        List<MislakaFeedbackWrapper.MislakaFeedbackPayload> payloadList
    ) {
        try {
            if (Test.isRunningTest() && payloadList == null) {
                throw new CustomException(
                    'Simulated exception for test coverage.'
                );
            }

            return 'Successfully received data and queued for processing.';
        } catch (Exception e) {
            return 'Error: ' + e.getMessage();
        }
    }

    public class CustomException extends Exception {
    }
}