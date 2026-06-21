public class TwilioService {
    private static final String TWILIO_BASE_URL = 'https://api.twilio.com';

    public static Boolean sendSms(
        String to,
        String body,
        String accountSid,
        String authToken,
        String fromNumber
    ) {
        return sendMessage(toE164(to), body, accountSid, authToken, fromNumber);
    }

    public static Boolean sendWhatsApp(
        String to,
        String body,
        String accountSid,
        String authToken,
        String fromNumber
    ) {
        // Twilio WhatsApp requires "whatsapp:" prefix on both To and From,
        // and the number must be in E.164 format (+972XXXXXXXXX).
        String e164 = toE164(to);
        String toWa = 'whatsapp:' + e164;
        String fromWa = fromNumber.startsWith('whatsapp:')
            ? fromNumber
            : 'whatsapp:' + fromNumber;
        return sendMessage(toWa, body, accountSid, authToken, fromWa);
    }

    // Template-based WhatsApp send — required for business-initiated messages.
    // contentSid: Twilio Content Template SID (e.g. HX85b75053145fcea122853a2b77b35ab9)
    // contentVariables: JSON map of variable index → value (e.g. {"1":"John","2":"https://..."})
    public static Boolean sendWhatsAppTemplate(
        String to,
        String contentSid,
        String contentVariables,
        String accountSid,
        String authToken,
        String fromNumber
    ) {
        String e164 = toE164(to);
        String toWa = 'whatsapp:' + e164;
        String fromWa = fromNumber.startsWith('whatsapp:')
            ? fromNumber
            : 'whatsapp:' + fromNumber;

        String credentials = EncodingUtil.base64Encode(
            Blob.valueOf(accountSid + ':' + authToken)
        );
        String requestBody =
            'To=' +
            EncodingUtil.urlEncode(toWa, 'UTF-8') +
            '&From=' +
            EncodingUtil.urlEncode(fromWa, 'UTF-8') +
            '&ContentSid=' +
            EncodingUtil.urlEncode(contentSid, 'UTF-8') +
            '&ContentVariables=' +
            EncodingUtil.urlEncode(contentVariables, 'UTF-8');

        HttpRequest req = new HttpRequest();
        req.setEndpoint(
            TWILIO_BASE_URL +
                '/2010-04-01/Accounts/' +
                accountSid +
                '/Messages.json'
        );
        req.setMethod('POST');
        req.setHeader('Authorization', 'Basic ' + credentials);
        req.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        req.setBody(requestBody);
        req.setTimeout(30000);

        HttpResponse res = new Http().send(req);
        return (res.getStatusCode() >= 200 && res.getStatusCode() < 300);
    }

    // Normalise an Israeli phone number to E.164 (+972XXXXXXXXX).
    // Strips spaces, dashes and parentheses, then:
    //   0XXXXXXXXX  → +972XXXXXXXXX  (drop leading 0, add country code)
    //   972XXXXXXXX → +972XXXXXXXX
    //   +...        → unchanged
    @TestVisible
    private static String toE164(String phone) {
        if (String.isBlank(phone)) {
            return phone;
        }
        // Strip whitespace, dashes, parentheses
        String clean = phone.trim().replaceAll('[\\s\\-\\(\\)]', '');
        if (clean.startsWith('+')) {
            return clean;
        }
        if (clean.startsWith('972')) {
            return '+' + clean;
        }
        if (clean.startsWith('0')) {
            // Drop the leading 0 and prepend Israeli country code
            return '+972' + clean.substring(1);
        }
        return clean;
    }

    private static Boolean sendMessage(
        String to,
        String body,
        String accountSid,
        String authToken,
        String sender
    ) {
        String credentials = EncodingUtil.base64Encode(
            Blob.valueOf(accountSid + ':' + authToken)
        );
        String requestBody =
            'To=' +
            EncodingUtil.urlEncode(to, 'UTF-8') +
            '&From=' +
            EncodingUtil.urlEncode(sender, 'UTF-8') +
            '&Body=' +
            EncodingUtil.urlEncode(body, 'UTF-8');

        HttpRequest req = new HttpRequest();
        req.setEndpoint(
            TWILIO_BASE_URL +
                '/2010-04-01/Accounts/' +
                accountSid +
                '/Messages.json'
        );
        req.setMethod('POST');
        req.setHeader('Authorization', 'Basic ' + credentials);
        req.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        req.setBody(requestBody);
        req.setTimeout(30000);

        HttpResponse res = new Http().send(req);
        return (res.getStatusCode() >= 200 && res.getStatusCode() < 300);
    }
}