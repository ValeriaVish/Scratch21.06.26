public class MessagingService {
    private static final Integer CREDITS_PER_MESSAGE = 1;

    // ── Entry points ────────────────────────────────────────────────────────

    public static void sendSms(String to, String messageBody) {
        Messaging_Settings__c settings = getSettings();
        checkQuota(settings, 'SMS');
        Boolean ok = false;
        String error;
        try {
            ok = TwilioService.sendSms(
                to,
                messageBody,
                settings.Twilio_Account_SID__c,
                settings.Twilio_Auth_Token__c,
                settings.Twilio_SMS_From__c
            );
        } catch (Exception e) {
            error = e.getMessage();
        }
        logAndDeduct(settings, 'SMS', to, messageBody, ok, error);
    }

    public static void sendWhatsApp(String to, String messageBody) {
        Messaging_Settings__c settings = getSettings();
        checkQuota(settings, 'WhatsApp');
        Boolean ok = false;
        String error;
        try {
            ok = TwilioService.sendWhatsApp(
                to,
                messageBody,
                settings.Twilio_Account_SID__c,
                settings.Twilio_Auth_Token__c,
                settings.Twilio_WhatsApp_From__c
            );
        } catch (Exception e) {
            error = e.getMessage();
        }
        logAndDeduct(settings, 'WhatsApp', to, messageBody, ok, error);
    }

    // Template-based WhatsApp — required for all business-initiated messages.
    // variables: map of template variable index (1, 2, …) → value.
    // Template SID is read from WhatsApp_POA_Template_SID__c on Messaging_Settings__c.
    public static void sendWhatsAppTemplate(
        String to,
        String contentSid,
        Map<Integer, String> variables
    ) {
        Messaging_Settings__c settings = getSettings();
        checkQuota(settings, 'WhatsApp');
        Boolean ok = false;
        String error;
        String contentVariables = buildContentVariables(variables);
        try {
            ok = TwilioService.sendWhatsAppTemplate(
                to,
                contentSid,
                contentVariables,
                settings.Twilio_Account_SID__c,
                settings.Twilio_Auth_Token__c,
                settings.Twilio_WhatsApp_From__c
            );
        } catch (Exception e) {
            error = e.getMessage();
        }
        logAndDeduct(
            settings,
            'WhatsApp',
            to,
            'Template:' + contentSid,
            ok,
            error
        );
    }

    // Simple email (no attachments) — builds the SingleEmailMessage internally.
    // Returns true only if Salesforce accepted the send (see the overload below).
    public static Boolean sendEmail(
        String toAddress,
        String subject,
        String htmlBody
    ) {
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ toAddress });
        mail.setSubject(subject);
        mail.setHtmlBody(htmlBody);
        mail.setSaveAsActivity(false);
        return sendEmail(mail);
    }

    // Pre-built email (attachments, CC, BCC, OrgWide address, etc.) — routes
    // through quota check + logging before dispatching.
    //
    // Returns true when Salesforce accepted the send (SendEmailResult.isSuccess()),
    // false when it did not (e.g. unverified sender domain → INSUFFICIENT_ACCESS,
    // daily limit, blank recipient). Callers MUST check the return value: a false
    // means the email never left the org. The Message_Log__c row is written either
    // way (Status Sent/Failed) so the failure reason is always auditable — that is
    // why this method does NOT throw, and why callers should surface the failure
    // without rolling back this transaction.
    public static Boolean sendEmail(Messaging.SingleEmailMessage mail) {
        Messaging_Settings__c settings = getSettings();
        checkQuota(settings);
        Boolean ok = false;
        String error;
        try {
            Messaging.SendEmailResult[] results = Messaging.sendEmail(
                new List<Messaging.SingleEmailMessage>{ mail }
            );
            ok = results[0].isSuccess();
            if (!ok) {
                error = results[0].getErrors()[0].getMessage();
            }
        } catch (Exception e) {
            error = e.getMessage();
        }
        String recipient = (mail.getToAddresses() != null &&
            !mail.getToAddresses().isEmpty())
            ? mail.getToAddresses()[0]
            : '';
        logAndDeduct(
            settings,
            'Email',
            recipient,
            mail.getSubject(),
            ok,
            error
        );
        return ok;
    }

    // Bulk send — all Twilio callouts first, then a single DML batch at the
    // end. Prevents "uncommitted work pending" errors that occur if you
    // interleave DML and callouts inside a loop.
    public static void sendBulk(List<MessagingBulkMessage> messages) {
        if (messages == null || messages.isEmpty()) {
            return;
        }
        Messaging_Settings__c settings = getSettings();
        if (settings.Is_Blocked__c == true) {
            throw new MessagingException(
                'Messaging is blocked for this org. Add credits to re-enable.'
            );
        }
        Integer smsCount = 0, waCount = 0;
        for (MessagingBulkMessage msg : messages) {
            if (msg.channel == 'WhatsApp') {
                waCount++;
            } else {
                smsCount++;
            }
        }
        Decimal smsRemaining = settings.SMS_Credits_Remaining__c != null
            ? settings.SMS_Credits_Remaining__c
            : 0;
        Decimal waRemaining = settings.WhatsApp_Credits_Remaining__c != null
            ? settings.WhatsApp_Credits_Remaining__c
            : 0;
        if (smsCount > 0 && smsRemaining < smsCount) {
            throw new MessagingException(
                'Insufficient SMS credits for ' +
                    smsCount +
                    ' messages. Remaining: ' +
                    smsRemaining.intValue()
            );
        }
        if (waCount > 0 && waRemaining < waCount) {
            throw new MessagingException(
                'Insufficient WhatsApp credits for ' +
                    waCount +
                    ' messages. Remaining: ' +
                    waRemaining.intValue()
            );
        }

        // Phase 1: all callouts, no DML
        List<Boolean> results = new List<Boolean>();
        List<String> errors = new List<String>();
        for (MessagingBulkMessage msg : messages) {
            try {
                Boolean ok;
                if (msg.channel == 'WhatsApp') {
                    ok = TwilioService.sendWhatsApp(
                        msg.to,
                        msg.body,
                        settings.Twilio_Account_SID__c,
                        settings.Twilio_Auth_Token__c,
                        settings.Twilio_WhatsApp_From__c
                    );
                } else {
                    ok = TwilioService.sendSms(
                        msg.to,
                        msg.body,
                        settings.Twilio_Account_SID__c,
                        settings.Twilio_Auth_Token__c,
                        settings.Twilio_SMS_From__c
                    );
                }
                results.add(ok);
                errors.add(null);
            } catch (Exception e) {
                results.add(false);
                errors.add(e.getMessage());
            }
        }

        // Phase 2: all DML
        Integer smsDeduct = 0, waDeduct = 0;
        List<Message_Log__c> logs = new List<Message_Log__c>();
        for (Integer i = 0; i < messages.size(); i++) {
            MessagingBulkMessage msg = messages[i];
            Boolean ok = results[i];
            String err = errors[i];
            if (ok) {
                if (msg.channel == 'WhatsApp') {
                    waDeduct++;
                } else {
                    smsDeduct++;
                }
            }
            Message_Log__c log = new Message_Log__c();
            log.Channel__c = msg.channel;
            log.Recipient__c = msg.to != null &&
                msg.to.length() > 255
                ? msg.to.substring(0, 255)
                : msg.to;
            log.Message_Preview__c = msg.body != null &&
                msg.body.length() > 500
                ? msg.body.substring(0, 500)
                : msg.body;
            log.Status__c = ok ? 'Sent' : 'Failed';
            log.Sent_At__c = DateTime.now();
            log.Credits_Used__c = ok ? CREDITS_PER_MESSAGE : 0;
            if (!ok && String.isNotBlank(err)) {
                log.Error_Message__c = err.length() > 255
                    ? err.substring(0, 255)
                    : err;
            }
            logs.add(log);
        }
        if (!logs.isEmpty()) {
            insert logs;
        }
        if ((smsDeduct > 0 || waDeduct > 0) && settings.Id != null) {
            if (smsDeduct > 0) {
                settings.SMS_Credits_Remaining__c = Math.max(
                    0,
                    smsRemaining - smsDeduct
                );
            }
            if (waDeduct > 0) {
                settings.WhatsApp_Credits_Remaining__c = Math.max(
                    0,
                    waRemaining - waDeduct
                );
            }
            update settings;
        }
    }

    // Reset remaining credits to the monthly allocation for each channel.
    // Called by MonthlyUsageReportScheduler on the first of each month.
    public static void resetMonthlyCredits() {
        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        if (s == null || s.Id == null) {
            return;
        }
        Boolean changed = false;
        if (
            s.SMS_Monthly_Allocation__c != null &&
            s.SMS_Monthly_Allocation__c > 0
        ) {
            Decimal alloc = s.SMS_Monthly_Allocation__c;
            s.SMS_Credits_Remaining__c = alloc;
            s.SMS_Credits_Total__c =
                (s.SMS_Credits_Total__c != null ? s.SMS_Credits_Total__c : 0) +
                alloc;
            changed = true;
        }
        if (
            s.WhatsApp_Monthly_Allocation__c != null &&
            s.WhatsApp_Monthly_Allocation__c > 0
        ) {
            Decimal alloc = s.WhatsApp_Monthly_Allocation__c;
            s.WhatsApp_Credits_Remaining__c = alloc;
            s.WhatsApp_Credits_Total__c =
                (s.WhatsApp_Credits_Total__c != null
                    ? s.WhatsApp_Credits_Total__c
                    : 0) + alloc;
            changed = true;
        }
        if (changed) {
            s.Is_Blocked__c = false;
            update s;
        }
    }

    // Add purchased credits per channel ('SMS' or 'WhatsApp') and unblock if blocked
    public static void addCredits(Integer credits, String channel) {
        Messaging_Settings__c settings = Messaging_Settings__c.getOrgDefaults();
        if (settings == null) {
            settings = new Messaging_Settings__c();
        }
        if (channel == 'SMS') {
            Decimal cur = settings.SMS_Credits_Remaining__c != null
                ? settings.SMS_Credits_Remaining__c
                : 0;
            Decimal tot = settings.SMS_Credits_Total__c != null
                ? settings.SMS_Credits_Total__c
                : 0;
            settings.SMS_Credits_Remaining__c = cur + credits;
            settings.SMS_Credits_Total__c = tot + credits;
        } else if (channel == 'WhatsApp') {
            Decimal cur = settings.WhatsApp_Credits_Remaining__c != null
                ? settings.WhatsApp_Credits_Remaining__c
                : 0;
            Decimal tot = settings.WhatsApp_Credits_Total__c != null
                ? settings.WhatsApp_Credits_Total__c
                : 0;
            settings.WhatsApp_Credits_Remaining__c = cur + credits;
            settings.WhatsApp_Credits_Total__c = tot + credits;
        }
        settings.Is_Blocked__c = false;
        upsert settings;
    }

    // JSON-based bulk entry point so callers (e.g. SmsService) don't need
    // to reference the MessagingBulkMessage type in their compile unit.
    // Each element must have: channel ('SMS'|'WhatsApp'), to, body.
    public static void sendBulkJson(String messagesJson) {
        List<Object> raw = (List<Object>) JSON.deserializeUntyped(messagesJson);
        List<MessagingBulkMessage> msgs = new List<MessagingBulkMessage>();
        for (Object o : raw) {
            Map<String, Object> m = (Map<String, Object>) o;
            msgs.add(
                new MessagingBulkMessage(
                    (String) m.get('channel'),
                    (String) m.get('to'),
                    (String) m.get('body')
                )
            );
        }
        sendBulk(msgs);
    }

    public class MessagingException extends Exception {
    }

    // Builds Twilio ContentVariables JSON: {"1":"value1","2":"value2"}
    private static String buildContentVariables(
        Map<Integer, String> variables
    ) {
        List<String> pairs = new List<String>();
        for (Integer key : variables.keySet()) {
            String val = variables.get(key) != null ? variables.get(key) : '';
            pairs.add('"' + key + '":"' + val.replaceAll('"', '\\\\"') + '"');
        }
        return '{' + String.join(pairs, ',') + '}';
    }

    // Returns true if there are enough credits to send on the requested channels.
    // Call this synchronously before enqueueing async work so the UI gets immediate feedback.
    public static Boolean hasCredits(Boolean sms, Boolean whatsapp) {
        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        if (s == null)
            return false;
        if (s.Is_Blocked__c == true)
            return false;
        if (sms == true) {
            Decimal rem = s.SMS_Credits_Remaining__c != null
                ? s.SMS_Credits_Remaining__c
                : 0;
            if (rem < CREDITS_PER_MESSAGE)
                return false;
        }
        if (whatsapp == true) {
            Decimal rem = s.WhatsApp_Credits_Remaining__c != null
                ? s.WhatsApp_Credits_Remaining__c
                : 0;
            if (rem < CREDITS_PER_MESSAGE)
                return false;
        }
        return true;
    }

    // ── Private helpers ──────────────────────────────────────────────────────

    // Hierarchy custom settings' getOrgDefaults() returns an empty SObject
    // (Id=null) when no org-default row exists — it never returns null.
    // Callers must tolerate `Id == null`; do not assume the record is persisted.
    private static Messaging_Settings__c getSettings() {
        return Messaging_Settings__c.getOrgDefaults();
    }

    // No DML here — auto-block happens in logAndDeduct after the callout,
    // which avoids "uncommitted work pending" errors when callouts follow.
    private static void checkQuota(Messaging_Settings__c settings) {
        if (settings.Is_Blocked__c == true) {
            throw new MessagingException(
                'Messaging is blocked for this org. Add credits to re-enable.'
            );
        }
    }

    private static void checkQuota(
        Messaging_Settings__c settings,
        String channel
    ) {
        if (settings.Is_Blocked__c == true) {
            throw new MessagingException(
                'Messaging is blocked for this org. Add credits to re-enable.'
            );
        }
        Decimal remaining = channel == 'SMS'
            ? (settings.SMS_Credits_Remaining__c != null
                  ? settings.SMS_Credits_Remaining__c
                  : 0)
            : (settings.WhatsApp_Credits_Remaining__c != null
                  ? settings.WhatsApp_Credits_Remaining__c
                  : 0);
        if (remaining < CREDITS_PER_MESSAGE) {
            throw new MessagingException(
                'Insufficient ' +
                    channel +
                    ' credits. Top up to continue sending.'
            );
        }
    }

    private static void logAndDeduct(
        Messaging_Settings__c settings,
        String channel,
        String recipient,
        String msgPreview,
        Boolean success,
        String errorMsg
    ) {
        Boolean creditsChanged = false;
        if (success) {
            if (channel == 'SMS') {
                Decimal rem = settings.SMS_Credits_Remaining__c != null
                    ? settings.SMS_Credits_Remaining__c
                    : 0;
                settings.SMS_Credits_Remaining__c = Math.max(
                    0,
                    rem - CREDITS_PER_MESSAGE
                );
                creditsChanged = true;
            } else if (channel == 'WhatsApp') {
                Decimal rem = settings.WhatsApp_Credits_Remaining__c != null
                    ? settings.WhatsApp_Credits_Remaining__c
                    : 0;
                settings.WhatsApp_Credits_Remaining__c = Math.max(
                    0,
                    rem - CREDITS_PER_MESSAGE
                );
                creditsChanged = true;
            }
            // Email and any other channel: nothing changes on settings.
        }
        // Skip the update entirely when nothing changed (Email channel) or when
        // the settings row doesn't actually exist in the DB (Id == null because
        // no org-default has ever been created). Either case used to throw
        // MISSING_ARGUMENT and surface as a misleading "Error sending email"
        // toast even though the email had already been delivered.
        if (creditsChanged && settings.Id != null) {
            update settings;
        }
        String preview = msgPreview != null &&
            msgPreview.length() > 500
            ? msgPreview.substring(0, 500)
            : msgPreview;
        Message_Log__c log = new Message_Log__c();
        log.Channel__c = channel;
        log.Recipient__c = recipient != null &&
            recipient.length() > 255
            ? recipient.substring(0, 255)
            : recipient;
        log.Message_Preview__c = preview;
        log.Status__c = success ? 'Sent' : 'Failed';
        log.Sent_At__c = DateTime.now();
        log.Credits_Used__c = success ? CREDITS_PER_MESSAGE : 0;
        if (!success && String.isNotBlank(errorMsg)) {
            log.Error_Message__c = errorMsg.length() > 255
                ? errorMsg.substring(0, 255)
                : errorMsg;
        }
        insert log;
    }
}