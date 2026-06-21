public with sharing class VerifyEmail implements Messaging.InboundEmailHandler {
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

    public Messaging.InboundEmailResult handleInboundEmail(
        Messaging.InboundEmail email,
        Messaging.InboundEnvelope envelope
    ) {
        Messaging.InboundEmailResult result = new Messaging.InboundEmailResult();

        String senderEmail = envelope.fromAddress;
        String emailBody = email.plainTextBody;
        String verificationUrl = extractVerificationUrl(emailBody);

        if (String.isNotBlank(verificationUrl)) {
            // Create a new verification record
            Email_Verification__c verification = new Email_Verification__c();
            verification.Email__c = senderEmail;
            verification.Verification_URL__c = verificationUrl;
            insert verification;

            System.debug(
                'Stored verification URL: ' +
                    verificationUrl +
                    'record id: ' +
                    verification.Id
            );
            pub.publishNotification(
                'Stored verification URL: ' + verificationUrl,
                verification.Id,
                null,
                UserInfo.getUserId()
            );
        } else {
            pub.publishNotification(
                'No verification URL found in email.' + emailBody,
                UserInfo.getUserId(),
                null,
                UserInfo.getUserId()
            );
            System.debug('No verification URL found in email.' + emailBody);
        }

        return result;
    }

    // Method to extract the verification URL using regex
    private String extractVerificationUrl(String emailBody) {
        String urlPattern = '(https?://[\\w\\-\\.]+(:\\d+)?(/[\\w\\-\\./?%&=]*)?)';
        Pattern regexPattern = Pattern.compile(urlPattern);
        Matcher matcher = regexPattern.matcher(emailBody);

        if (matcher.find()) {
            return matcher.group(1);
        }
        return null;
    }
}