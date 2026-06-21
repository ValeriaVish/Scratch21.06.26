@RestResource(urlMapping='/FeedbackService')
global with sharing class FeedbackService {
    @HttpPost
    global static String processFeedback() {
        try {
            NotificationPublisher pub = new NotificationPublisher(
                'Productive_B2B'
            );
            String jsonString = RestContext.request.requestBody.toString();
            FeedbackWrapper.MislakaFeedbackPayload payload = (FeedbackWrapper.MislakaFeedbackPayload) JSON.deserialize(
                jsonString,
                FeedbackWrapper.MislakaFeedbackPayload.class
            );

            String carrierVatNumber = payload.feedbackData.MISPAR_MEZAHE_PONE;

            Account carrier = ProdukziaWrapper.getCarrierId(carrierVatNumber);
            Load_Identifier__c log = FeedBackWrapper.getLog(
                payload.loadKey,
                'Mislaka'
            );

            System.enqueueJob(
                new MislakaFeedbackController(
                    log,
                    payload.feedbackData,
                    carrier
                )
            );
            return 'Successfully received data and queued for processing.';
        } catch (Exception e) {
            return 'Error: ' + e.getMessage();
        }
    }
}