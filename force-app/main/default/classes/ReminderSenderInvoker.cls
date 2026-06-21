public class ReminderSenderInvoker {
    @InvocableMethod(label='Send All Reminders Asynchronously')
    public static void send(List<Request> inputList) {
        if (inputList == null || inputList.isEmpty())
            return;

        Request input = inputList[0];
        System.enqueueJob(
            new ReminderSenderQueueable(
                input.recipients,
                input.links,
                input.whatsappUrls,
                input.senders,
                input.sendViaEmail,
                input.sendViaWhatsapp,
                input.sendViaSMS,
                input.url
            )
        );
    }

    public class Request {
        @InvocableVariable
        public List<String> recipients;
        @InvocableVariable
        public List<String> links;
        @InvocableVariable
        public List<String> whatsappUrls;
        @InvocableVariable
        public List<String> senders;
        @InvocableVariable
        public List<Boolean> sendViaEmail;
        @InvocableVariable
        public List<Boolean> sendViaWhatsapp;
        @InvocableVariable
        public List<Boolean> sendViaSMS;
        @InvocableVariable
        public String url;
    }
}