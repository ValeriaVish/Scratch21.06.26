public class MessagingBulkMessage {
    public String channel; // 'SMS' or 'WhatsApp'
    public String to;
    public String body;

    public MessagingBulkMessage(String channel, String to, String body) {
        this.channel = channel;
        this.to = to;
        this.body = body;
    }
}