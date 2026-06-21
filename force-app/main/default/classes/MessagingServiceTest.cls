@isTest
private class MessagingServiceTest {
    private static Messaging_Settings__c buildSettings(
        Integer credits,
        Boolean blocked
    ) {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Twilio_Account_SID__c = 'ACtest';
        s.Twilio_Auth_Token__c = 'tokentest';
        s.Twilio_SMS_From__c = '+15005550006';
        s.Twilio_WhatsApp_From__c = '+14155238886';
        s.Admin_Contact_Email__c = 'test@example.com';
        s.SMS_Credits_Remaining__c = credits;
        s.SMS_Credits_Total__c = credits;
        s.WhatsApp_Credits_Remaining__c = credits;
        s.WhatsApp_Credits_Total__c = credits;
        s.Is_Blocked__c = blocked;
        upsert s;
        return s;
    }

    @isTest
    static void sendSms_success_deductsCredit() {
        buildSettings(10, false);
        MockHttpCallout mock = new MockHttpCallout();
        mock.success = true;
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        MessagingService.sendSms('+972501234567', 'hello');
        Test.stopTest();

        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(
            9,
            s.SMS_Credits_Remaining__c.intValue(),
            'SMS credit should be deducted'
        );

        List<Message_Log__c> logs = [
            SELECT Status__c, Credits_Used__c, Channel__c
            FROM Message_Log__c
        ];
        System.assertEquals(1, logs.size());
        System.assertEquals('Sent', logs[0].Status__c);
        System.assertEquals(1, logs[0].Credits_Used__c.intValue());
        System.assertEquals('SMS', logs[0].Channel__c);
    }

    @isTest
    static void sendSms_twilioFail_logsFailedNoDeduct() {
        buildSettings(10, false);
        MockHttpCallout mock = new MockHttpCallout();
        mock.fail = true;
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        MessagingService.sendSms('+972501234567', 'hello');
        Test.stopTest();

        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(
            10,
            s.SMS_Credits_Remaining__c.intValue(),
            'credit should not be deducted on failure'
        );

        List<Message_Log__c> logs = [
            SELECT Status__c, Credits_Used__c
            FROM Message_Log__c
        ];
        System.assertEquals(1, logs.size());
        System.assertEquals('Failed', logs[0].Status__c);
        System.assertEquals(0, logs[0].Credits_Used__c.intValue());
    }

    @isTest
    static void sendSms_blocked_throwsException() {
        buildSettings(10, true);

        Test.startTest();
        try {
            MessagingService.sendSms('+972501234567', 'hello');
            System.assert(false, 'expected exception');
        } catch (MessagingService.MessagingException e) {
            System.assert(e.getMessage().contains('blocked'), e.getMessage());
        }
        Test.stopTest();
    }

    @isTest
    static void sendSms_noCredits_throwsException() {
        buildSettings(0, false);

        Test.startTest();
        try {
            MessagingService.sendSms('+972501234567', 'hello');
            System.assert(false, 'expected exception');
        } catch (MessagingService.MessagingException e) {
            System.assert(e.getMessage().contains('credits'), e.getMessage());
        }
        Test.stopTest();
    }

    @isTest
    static void sendSms_lastCredit_setsBlocked() {
        buildSettings(1, false);
        MockHttpCallout mock = new MockHttpCallout();
        mock.success = true;
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        MessagingService.sendSms('+972501234567', 'hello');
        Test.stopTest();

        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(0, s.SMS_Credits_Remaining__c.intValue());
    }

    @isTest
    static void sendWhatsApp_success_logsCorrectChannel() {
        buildSettings(10, false);
        MockHttpCallout mock = new MockHttpCallout();
        mock.success = true;
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        MessagingService.sendWhatsApp('+972501234567', 'hello wa');
        Test.stopTest();

        List<Message_Log__c> logs = [
            SELECT Channel__c, Status__c
            FROM Message_Log__c
        ];
        System.assertEquals(1, logs.size());
        System.assertEquals('WhatsApp', logs[0].Channel__c);
        System.assertEquals('Sent', logs[0].Status__c);
    }

    @isTest
    static void sendEmail_success_logsEmail() {
        buildSettings(10, false);

        Test.startTest();
        MessagingService.sendEmail(
            'test@example.com',
            'Subject',
            '<p>body</p>'
        );
        Test.stopTest();

        List<Message_Log__c> logs = [
            SELECT Channel__c, Status__c
            FROM Message_Log__c
        ];
        System.assertEquals(1, logs.size());
        System.assertEquals('Email', logs[0].Channel__c);
    }

    @isTest
    static void sendBulk_success_deductsAllCredits() {
        buildSettings(10, false);
        MockHttpCallout mock = new MockHttpCallout();
        mock.success = true;
        Test.setMock(HttpCalloutMock.class, mock);

        List<MessagingBulkMessage> msgs = new List<MessagingBulkMessage>{
            new MessagingBulkMessage('SMS', '+972501111111', 'msg1'),
            new MessagingBulkMessage('WhatsApp', '+972502222222', 'msg2')
        };

        Test.startTest();
        MessagingService.sendBulk(msgs);
        Test.stopTest();

        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(
            9,
            s.SMS_Credits_Remaining__c.intValue(),
            'SMS deducted'
        );
        System.assertEquals(
            9,
            s.WhatsApp_Credits_Remaining__c.intValue(),
            'WhatsApp deducted'
        );

        List<Message_Log__c> logs = [
            SELECT Status__c
            FROM Message_Log__c
            WHERE Status__c = 'Sent'
        ];
        System.assertEquals(2, logs.size());
    }

    @isTest
    static void sendBulk_insufficientCredits_throwsException() {
        buildSettings(1, false);

        List<MessagingBulkMessage> msgs = new List<MessagingBulkMessage>{
            new MessagingBulkMessage('SMS', '+972501111111', 'a'),
            new MessagingBulkMessage('SMS', '+972502222222', 'b')
        };

        Test.startTest();
        try {
            MessagingService.sendBulk(msgs);
            System.assert(false, 'expected exception');
        } catch (MessagingService.MessagingException e) {
            System.assert(
                e.getMessage().contains('Insufficient'),
                e.getMessage()
            );
        }
        Test.stopTest();
    }

    @isTest
    static void sendBulkJson_parsesAndSends() {
        buildSettings(10, false);
        MockHttpCallout mock = new MockHttpCallout();
        mock.success = true;
        Test.setMock(HttpCalloutMock.class, mock);

        String json =
            '[{"channel":"SMS","to":"+972501111111","body":"hi"},' +
            '{"channel":"WhatsApp","to":"+972502222222","body":"hello"}]';

        Test.startTest();
        MessagingService.sendBulkJson(json);
        Test.stopTest();

        List<Message_Log__c> logs = [
            SELECT Id
            FROM Message_Log__c
            WHERE Status__c = 'Sent'
        ];
        System.assertEquals(2, logs.size());
    }

    @isTest
    static void addCredits_increasesBalanceAndUnblocks() {
        buildSettings(0, true);

        Test.startTest();
        MessagingService.addCredits(500, 'SMS');
        MessagingService.addCredits(300, 'WhatsApp');
        Test.stopTest();

        Messaging_Settings__c s = Messaging_Settings__c.getOrgDefaults();
        System.assertEquals(500, s.SMS_Credits_Remaining__c.intValue());
        System.assertEquals(300, s.WhatsApp_Credits_Remaining__c.intValue());
        System.assertEquals(
            false,
            s.Is_Blocked__c,
            'should unblock after adding credits'
        );
    }

    @isTest
    static void sendSms_settingsExistNoCredits_throwsMessagingException() {
        // Settings exist (org default is always present after initial setup)
        // but credits are 0 — expect MessagingException rather than a hard exception
        buildSettings(0, false);
        Test.startTest();
        try {
            MessagingService.sendSms('+972501234567', 'hello');
            System.assert(false, 'expected MessagingException');
        } catch (MessagingService.MessagingException e) {
            System.assert(
                String.isNotBlank(e.getMessage()),
                'exception should have a message'
            );
        }
        Test.stopTest();
    }

    // IMPORTANT: this regression test exercises the code path where
    // Messaging_Settings__c has NO org-default row (the exact condition
    // that crashed 1.240.0+ on NewCom_Production, 2026-05-26).
    // DO NOT call buildSettings(), addCredits(), or any helper that
    // upserts the org default — that would mask the regression.
    // DO NOT refactor a @TestSetup into this class that seeds Messaging_Settings__c.
    @isTest
    static void sendEmail_doesNotThrowWithoutOrgDefault() {
        // Pre-condition: no org-default row exists.
        System.assertEquals(
            0,
            [SELECT COUNT() FROM Messaging_Settings__c],
            'Test must run with no Messaging_Settings__c rows.'
        );

        Messaging.SingleEmailMessage m = new Messaging.SingleEmailMessage();
        m.setToAddresses(new List<String>{ 'regression@example.com' });
        m.setSubject('regression test');
        m.setHtmlBody('body');
        m.setSaveAsActivity(false);

        Test.startTest();
        try {
            MessagingService.sendEmail(m);
        } catch (DmlException dmlEx) {
            System.assert(
                false,
                'Regression: MessagingService.sendEmail must not surface a DmlException ' +
                    'when no Messaging_Settings__c org-default exists. Got: ' +
                    dmlEx.getMessage()
            );
        }
        Test.stopTest();

        // Side-effect assertion that's framing-independent: regardless of whether
        // the underlying platform send "succeeded" in test context, the
        // Message_Log__c insert at the end of logAndDeduct runs unconditionally.
        Integer logCount = [
            SELECT COUNT()
            FROM Message_Log__c
            WHERE Channel__c = 'Email'
        ];
        System.assertEquals(
            1,
            logCount,
            'Expected exactly one Email Message_Log__c row from the send attempt.'
        );
    }
}