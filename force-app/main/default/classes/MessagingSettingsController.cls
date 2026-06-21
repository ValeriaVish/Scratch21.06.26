public with sharing class MessagingSettingsController {
    @AuraEnabled(cacheable=false)
    public static SettingsWrapper getSettings() {
        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        SettingsWrapper w = new SettingsWrapper();
        if (s != null) {
            w.twilioAccountSid = s.Twilio_Account_SID__c;
            w.twilioAuthToken = s.Twilio_Auth_Token__c;
            w.smsSenderNumber = s.Twilio_SMS_From__c;
            w.whatsappSenderNumber = s.Twilio_WhatsApp_From__c;
            w.adminContactEmail = s.Admin_Contact_Email__c;
            w.smsCreditsRemaining = s.SMS_Credits_Remaining__c != null
                ? s.SMS_Credits_Remaining__c.intValue()
                : 0;
            w.smsCreditsTotal = s.SMS_Credits_Total__c != null
                ? s.SMS_Credits_Total__c.intValue()
                : 0;
            w.whatsappCreditsRemaining = s.WhatsApp_Credits_Remaining__c != null
                ? s.WhatsApp_Credits_Remaining__c.intValue()
                : 0;
            w.whatsappCreditsTotal = s.WhatsApp_Credits_Total__c != null
                ? s.WhatsApp_Credits_Total__c.intValue()
                : 0;
            w.isBlocked = s.Is_Blocked__c == true;
        }
        return w;
    }

    @AuraEnabled
    public static void saveSettings(
        String twilioAccountSid,
        String twilioAuthToken,
        String smsSenderNumber,
        String whatsappSenderNumber,
        String adminContactEmail
    ) {
        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        if (s == null) {
            s = new Messaging_Settings__c();
        }
        if (String.isNotBlank(twilioAccountSid)) {
            s.Twilio_Account_SID__c = twilioAccountSid;
        }
        if (String.isNotBlank(twilioAuthToken)) {
            s.Twilio_Auth_Token__c = twilioAuthToken;
        }
        s.Twilio_SMS_From__c = smsSenderNumber;
        s.Twilio_WhatsApp_From__c = whatsappSenderNumber;
        s.Admin_Contact_Email__c = adminContactEmail;
        upsert s;
    }

    @AuraEnabled
    public static void addCredits(Integer credits, String channel) {
        if (credits == null || credits <= 0) {
            throw new AuraHandledException('יש להזין כמות קרדיטים חיובית');
        }
        if (channel != 'SMS' && channel != 'WhatsApp') {
            throw new AuraHandledException(
                'ערוץ לא חוקי. יש לבחור SMS או WhatsApp'
            );
        }
        MessagingService.addCredits(credits, channel);
    }

    @AuraEnabled
    public static void unblock() {
        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        if (s == null || s.Id == null) {
            return;
        }
        s.Is_Blocked__c = false;
        update s;
    }

    public class SettingsWrapper {
        @AuraEnabled
        public String twilioAccountSid;
        @AuraEnabled
        public String twilioAuthToken;
        @AuraEnabled
        public String smsSenderNumber;
        @AuraEnabled
        public String whatsappSenderNumber;
        @AuraEnabled
        public String adminContactEmail;
        @AuraEnabled
        public Integer smsCreditsRemaining;
        @AuraEnabled
        public Integer smsCreditsTotal;
        @AuraEnabled
        public Integer whatsappCreditsRemaining;
        @AuraEnabled
        public Integer whatsappCreditsTotal;
        @AuraEnabled
        public Boolean isBlocked;
    }
}