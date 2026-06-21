public class SendEmailQueueable implements Queueable, Database.AllowsCallouts {
    private String clientEmail;
    private String clientPassword;
    private List<String> carrierEmails;
    private List<String> subjects;
    private List<String> bodies;
    private Map<String, List<String>> attachments;

    public SendEmailQueueable(
        String clientEmail,
        String clientPassword,
        List<String> carrierEmails,
        List<String> subjects,
        List<String> bodies,
        Map<String, List<String>> attachments
    ) {
        this.clientEmail = clientEmail;
        this.clientPassword = clientPassword;
        this.carrierEmails = carrierEmails;
        this.subjects = subjects;
        this.bodies = bodies;
        this.attachments = attachments;
    }

    public void execute(QueueableContext context) {
        CpanelEmailService cp = new CpanelEmailService(); // Instantiate your Cpanel class
        System.debug('clientEmail: ' + clientEmail);
        System.debug('clientPassword: ' + clientPassword);
        for (Integer i = 0; i < carrierEmails.size(); i++) {
            List<String> attachmentsList = attachments.get(carrierEmails[i]);
            Map<String, Object> response = cp.sendEmailWithAttachments(
                clientEmail,
                clientPassword,
                carrierEmails[i],
                subjects[i],
                bodies[i],
                attachmentsList
            );
            System.debug(
                'Email Sending Response for ' +
                    carrierEmails[i] +
                    ': ' +
                    response
            );
        }
    }
}