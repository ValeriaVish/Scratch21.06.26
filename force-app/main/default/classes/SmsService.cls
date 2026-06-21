public class SmsService {
    // Generic SMS — delegates to MessagingService (Twilio) with credit
    // tracking. The `sender` param is kept for API compatibility but ignored
    // since the From number comes from Messaging_Settings__c.
    @future(callout=true)
    public static void sendGenericSmsAsync(
        String sender,
        String recipient,
        String message
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
        Id currentUserId = UserInfo.getUserId();
        try {
            MessagingService.sendSms(recipient, message);
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בשליחת SMS - ' + e.getMessage(),
                currentUserId,
                null,
                currentUserId
            );
        }
    }

    // Generic WhatsApp — delegates to MessagingService (Twilio).
    // Legacy params senderUri and url are ignored; config comes from
    // Messaging_Settings__c.
    @future(callout=true)
    public static void sendGenericWhatsappAsync(
        String senderUri,
        String url,
        String recipient,
        String message
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
        Id currentUserId = UserInfo.getUserId();
        try {
            MessagingService.sendWhatsApp(recipient, message);
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בשליחת Whatsapp - ' + e.getMessage(),
                currentUserId,
                null,
                currentUserId
            );
        }
    }

    // POA SMS — delegates to MessagingService (Twilio) for credit tracking.
    @future(callout=true)
    public static void sendSmsAsync(
        String sender,
        String envelopId,
        String recipient,
        String recipientName,
        String ownerName,
        String company
    ) {
        NotificationPublisher pub = new NotificationPublisher(
            'Power_Of_Attorney'
        );
        Id currentUserId = UserInfo.getUserId();
        try {
            String fixedCompany = (company != null)
                ? company.replaceAll('"', '')
                : '';
            String msg =
                'שלום ' +
                recipientName +
                ' מצורף מסמך ייפוי כוח לחתימה עבור הזמנת מידעים מחברות הביטוח והמסלקה הפנסיונית : ' +
                'https://app2.easydoc.co.il/envelope/' +
                envelopId +
                '\n (כדי שהקישור יהיה פעיל שלח/י 👍 בחזרה)' +
                '\nבברכה ,' +
                fixedCompany;
            MessagingService.sendSms(recipient, msg);
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בשליחת SMS - ' + e.getMessage(),
                currentUserId,
                null,
                currentUserId
            );
        }
    }

    // POA WhatsApp — sends via approved Meta template (business-initiated messages
    // require a pre-approved template; free-form Body is blocked by Meta).
    // Template: profin_send_powerofattarny
    //   {{1}} = recipient name
    //   {{2}} = EasyDoc envelope link
    @future(callout=true)
    public static void sendWhatsappAsync(
        String senderUri,
        String envelopId,
        String recipient,
        String recipientName,
        String url,
        String ownerName,
        String company
    ) {
        NotificationPublisher pub = new NotificationPublisher(
            'Power_Of_Attorney'
        );
        Id currentUserId = UserInfo.getUserId();
        try {
            Messaging_Settings__c cfg = Messaging_Settings__c.getOrgDefaults();
            String templateSid = (cfg != null &&
                String.isNotBlank(cfg.WhatsApp_POA_Template_SID__c))
                ? cfg.WhatsApp_POA_Template_SID__c
                : 'HX85b75053145fcea122853a2b77b35ab9'; // profin_send_powerofattarny

            String envelopeLink =
                'https://app2.easydoc.co.il/envelope/' + envelopId;

            MessagingService.sendWhatsAppTemplate(
                recipient,
                templateSid,
                new Map<Integer, String>{
                    1 => recipientName,
                    2 => envelopeLink
                }
            );
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בשליחת Whatsapp - ' + e.getMessage(),
                currentUserId,
                null,
                currentUserId
            );
        }
    }

    // Report WhatsApp — sends via approved Meta template (profin_send_report).
    // Template: {{1}} = recipient name, {{2}} = report URL.
    // Free-form WhatsApp is blocked by Meta for business-initiated messages, so
    // the old sendGenericWhatsappAsync path no longer works for outbound sends.
    @future(callout=true)
    public static void sendReportWhatsappAsync(
        String recipient,
        String recipientName,
        String reportUrl
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
        Id currentUserId = UserInfo.getUserId();
        try {
            Messaging_Settings__c cfg = Messaging_Settings__c.getOrgDefaults();
            String templateSid = (cfg != null &&
                String.isNotBlank(cfg.WhatsApp_Report_Template_SID__c))
                ? cfg.WhatsApp_Report_Template_SID__c
                : 'HXf553496f8924803b3cd1bbeb56fd996f'; // profin_send_report
            MessagingService.sendWhatsAppTemplate(
                recipient,
                templateSid,
                new Map<Integer, String>{
                    1 => (recipientName != null ? recipientName : ''),
                    2 => (reportUrl != null ? reportUrl : '')
                }
            );
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בשליחת דוח בוואטסאפ - ' + e.getMessage(),
                currentUserId,
                null,
                currentUserId
            );
        }
    }

    // Bulk POA reminders — calls external gateway (Make.com) for bulk delivery;
    // checks and deducts credits via Messaging_Settings__c before/after the callout.
    @future(callout=true)
    public static void reminderSendBulkAsync(String messagesJson, String url) {
        Id currentUserId = UserInfo.getUserId();
        NotificationPublisher pub = new NotificationPublisher(
            'Power_Of_Attorney'
        );
        try {
            Object obj = JSON.deserializeUntyped(messagesJson);
            List<Object> objList = (List<Object>) obj;
            List<Map<String, Object>> messages = new List<Map<String, Object>>();
            for (Object o : objList) {
                messages.add((Map<String, Object>) o);
            }
            if (messages.isEmpty()) {
                return;
            }
            if (String.isEmpty(url)) {
                return;
            }

            // Credit check before callout (no DML here)
            Messaging_Settings__c cfg = Messaging_Settings__c.getOrgDefaults();
            if (cfg != null && cfg.Is_Blocked__c == true) {
                pub.publishNotification(
                    'שגיאה בשליחת תזכורות - שליחת הודעות חסומה',
                    currentUserId,
                    null,
                    currentUserId
                );
                return;
            }

            String body = '{"data":' + JSON.serialize(messages) + '}';
            HttpRequest req = new HttpRequest();
            req.setEndpoint(url);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody(body);
            HttpResponse res = new Http().send(req);

            if (res.getStatusCode() != 200) {
                pub.publishNotification(
                    'שגיאה בשליחת תזכורות ייפוי כוח מרובה - ' + res.getBody(),
                    currentUserId,
                    null,
                    currentUserId
                );
                return;
            }

            // Deduct credits after successful send (DML after callout is fine)
            if (cfg != null) {
                Integer count = messages.size();
                Decimal rem = cfg.Credits_Remaining__c != null
                    ? cfg.Credits_Remaining__c
                    : 0;
                cfg.Credits_Remaining__c = Math.max(0, rem - count);
                if (cfg.Credits_Remaining__c == 0) {
                    cfg.Is_Blocked__c = true;
                }
                update cfg;
            }

            pub.publishNotification(
                messages.size() + ' תזכורות לחתימה לייפוי כוח נשלחו',
                currentUserId,
                null,
                currentUserId
            );
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בשליחת תזכורות לייפוי כוח - ' + e.getMessage(),
                currentUserId,
                null,
                currentUserId
            );
        }
    }
}