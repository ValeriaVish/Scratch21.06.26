@isTest
private class MessagingSettingsControllerTest {
    @isTest
    static void getSettings_noRecord_returnsEmptyWrapper() {
        Test.startTest();
        MessagingSettingsController.SettingsWrapper w = MessagingSettingsController.getSettings();
        Test.stopTest();

        System.assertNotEquals(null, w);
        System.assertEquals(null, w.twilioAccountSid);
        System.assertEquals(0, w.smsCreditsRemaining);
        System.assertEquals(0, w.whatsappCreditsRemaining);
        System.assertEquals(false, w.isBlocked);
    }

    @isTest
    static void getSettings_withRecord_returnsMappedValues() {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Twilio_Account_SID__c = 'ACtest';
        s.Twilio_Auth_Token__c = 'token';
        s.Twilio_SMS_From__c = '+1234';
        s.Twilio_WhatsApp_From__c = '+5678';
        s.Admin_Contact_Email__c = 'admin@example.com';
        s.SMS_Credits_Remaining__c = 250;
        s.SMS_Credits_Total__c = 1000;
        s.WhatsApp_Credits_Remaining__c = 50;
        s.WhatsApp_Credits_Total__c = 200;
        s.Is_Blocked__c = false;
        upsert s;

        Test.startTest();
        MessagingSettingsController.SettingsWrapper w = MessagingSettingsController.getSettings();
        Test.stopTest();

        System.assertEquals('ACtest', w.twilioAccountSid);
        System.assertEquals('token', w.twilioAuthToken);
        System.assertEquals('+1234', w.smsSenderNumber);
        System.assertEquals('+5678', w.whatsappSenderNumber);
        System.assertEquals('admin@example.com', w.adminContactEmail);
        System.assertEquals(250, w.smsCreditsRemaining);
        System.assertEquals(1000, w.smsCreditsTotal);
        System.assertEquals(50, w.whatsappCreditsRemaining);
        System.assertEquals(200, w.whatsappCreditsTotal);
        System.assertEquals(false, w.isBlocked);
    }

    @isTest
    static void saveSettings_createsRecord() {
        Test.startTest();
        MessagingSettingsController.saveSettings(
            'ACnew',
            'tokennew',
            '+1000',
            '+2000',
            'new@example.com'
        );
        Test.stopTest();

        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        System.assertNotEquals(null, s);
        System.assertEquals('ACnew', s.Twilio_Account_SID__c);
        System.assertEquals('+1000', s.Twilio_SMS_From__c);
        System.assertEquals('+2000', s.Twilio_WhatsApp_From__c);
    }

    @isTest
    static void saveSettings_blankSidDoesNotOverwrite() {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Twilio_Account_SID__c = 'ACoriginal';
        s.Twilio_Auth_Token__c = 'tokenoriginal';
        upsert s;

        Test.startTest();
        MessagingSettingsController.saveSettings(
            '',
            '',
            '+9999',
            '+8888',
            'x@x.com'
        );
        Test.stopTest();

        Messaging_Settings__c updated = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(
            'ACoriginal',
            updated.Twilio_Account_SID__c,
            'blank SID should not overwrite'
        );
        System.assertEquals(
            'tokenoriginal',
            updated.Twilio_Auth_Token__c,
            'blank token should not overwrite'
        );
        System.assertEquals('+9999', updated.Twilio_SMS_From__c);
    }

    @isTest
    static void addCredits_validAmount_delegates() {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Credits_Remaining__c = 0;
        s.Credits_Total__c = 0;
        s.Is_Blocked__c = true;
        upsert s;

        Test.startTest();
        MessagingSettingsController.addCredits(200, 'SMS');
        MessagingSettingsController.addCredits(100, 'WhatsApp');
        Test.stopTest();

        Messaging_Settings__c updated = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(200, updated.SMS_Credits_Remaining__c.intValue());
        System.assertEquals(
            100,
            updated.WhatsApp_Credits_Remaining__c.intValue()
        );
        System.assertEquals(false, updated.Is_Blocked__c);
    }

    @isTest
    static void addCredits_zeroOrNull_throwsAuraException() {
        Test.startTest();
        try {
            MessagingSettingsController.addCredits(0, 'SMS');
            System.assert(false, 'expected exception');
        } catch (AuraHandledException e) {
            System.assertNotEquals(null, e.getMessage());
        }
        Test.stopTest();
    }

    @isTest
    static void unblock_setsBlockedFalse() {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Is_Blocked__c = true;
        s.Credits_Remaining__c = 50;
        upsert s;

        Test.startTest();
        MessagingSettingsController.unblock();
        Test.stopTest();

        Messaging_Settings__c updated = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(false, updated.Is_Blocked__c);
    }

    @isTest
    static void unblock_noRecord_doesNotThrow() {
        Test.startTest();
        MessagingSettingsController.unblock();
        Test.stopTest();
        System.assert(true, 'should complete without exception');
    }
}