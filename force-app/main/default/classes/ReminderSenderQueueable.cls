public class ReminderSenderQueueable implements Queueable {
    List<String> recipients;
    List<String> links;
    List<String> whatsappUrls;
    List<String> senders;
    List<Boolean> sendViaEmail;
    List<Boolean> sendViaWhatsapp;
    List<Boolean> sendViaSMS;
    String url;

    public ReminderSenderQueueable(
        List<String> recipients,
        List<String> links,
        List<String> whatsappUrls,
        List<String> senders,
        List<Boolean> sendViaEmail,
        List<Boolean> sendViaWhatsapp,
        List<Boolean> sendViaSMS,
        String url
    ) {
        this.recipients = recipients;
        this.links = links;
        this.whatsappUrls = whatsappUrls;
        this.senders = senders;
        this.sendViaEmail = sendViaEmail;
        this.sendViaWhatsapp = sendViaWhatsapp;
        this.sendViaSMS = sendViaSMS;
        this.url = url;
    }

    public void execute(QueueableContext context) {
        sendBulk();
    }

    // Bulk send SMS example
    private void sendBulk() {
        List<Map<String, String>> bulkSmsMessages = new List<Map<String, String>>();
        recipients = (recipients == null) ? new List<String>() : recipients;
        links = (links == null) ? new List<String>() : links;
        senders = (senders == null) ? new List<String>() : senders;

        Integer size = Math.min(
            recipients.size(),
            Math.min(links.size(), senders.size())
        );
        if (size != null && size != 0) {
            for (Integer i = 0; i < size; i++) {
                if (
                    String.isNotBlank(recipients[i]) &&
                    String.isNotBlank(links[i]) &&
                    String.isNotBlank(senders[i])
                ) {
                    Map<String, String> message = new Map<String, String>{
                        'recipient' => recipients[i],
                        'link' => links[i],
                        'sender' => senders[i]
                    };
                    if (
                        sendViaSMS != null &&
                        i < sendViaSMS.size() &&
                        sendViaSMS[i] == true
                    ) {
                        message.put('sms', 'true');
                    }
                    if (
                        sendViaWhatsapp != null &&
                        i < sendViaWhatsapp.size() &&
                        sendViaWhatsapp[i] == true
                    ) {
                        message.put('whatsapp', 'true');
                    }
                    bulkSmsMessages.add(message);
                }
            }
        }

        if (!bulkSmsMessages.isEmpty()) {
            String messagesJson = JSON.serialize(bulkSmsMessages);
            SmsService.reminderSendBulkAsync(messagesJson, url);
        }
    }
}