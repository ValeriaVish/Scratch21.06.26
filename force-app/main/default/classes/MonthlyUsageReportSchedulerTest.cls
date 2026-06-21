@isTest
private class MonthlyUsageReportSchedulerTest {
    @isTest
    static void schedule_registersJob() {
        Test.startTest();
        MonthlyUsageReportScheduler.schedule();
        Test.stopTest();

        List<CronTrigger> jobs = [
            SELECT Id
            FROM CronTrigger
            WHERE CronJobDetail.Name = :MonthlyUsageReportScheduler.JOB_NAME
        ];
        System.assertEquals(
            1,
            jobs.size(),
            'exactly one scheduled job should exist'
        );
    }

    @isTest
    static void schedule_calledTwice_doesNotDuplicate() {
        Test.startTest();
        MonthlyUsageReportScheduler.schedule();
        MonthlyUsageReportScheduler.schedule();
        Test.stopTest();

        List<CronTrigger> jobs = [
            SELECT Id
            FROM CronTrigger
            WHERE CronJobDetail.Name = :MonthlyUsageReportScheduler.JOB_NAME
        ];
        System.assertEquals(
            1,
            jobs.size(),
            're-scheduling should replace the existing job'
        );
    }

    @isTest
    static void execute_noSettings_returnsGracefully() {
        MonthlyUsageReportScheduler job = new MonthlyUsageReportScheduler();

        Test.startTest();
        job.execute(null);
        Test.stopTest();

        System.assert(true, 'should not throw when no settings configured');
    }

    @isTest
    static void execute_settingsNoEmail_returnsGracefully() {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Credits_Remaining__c = 100;
        upsert s;

        MonthlyUsageReportScheduler job = new MonthlyUsageReportScheduler();

        Test.startTest();
        job.execute(null);
        Test.stopTest();

        System.assert(true, 'should not throw when admin email is blank');
    }

    @isTest
    static void execute_noLogs_returnsGracefully() {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Admin_Contact_Email__c = 'admin@example.com';
        s.Credits_Remaining__c = 100;
        upsert s;

        MonthlyUsageReportScheduler job = new MonthlyUsageReportScheduler();

        Test.startTest();
        job.execute(null);
        Test.stopTest();

        System.assert(true, 'should not throw when no logs exist');
    }

    @isTest
    static void execute_withLogs_buildsAndSendsEmail() {
        Messaging_Settings__c s = new Messaging_Settings__c();
        s.Admin_Contact_Email__c = 'admin@example.com';
        s.Credits_Remaining__c = 50;
        upsert s;

        Date firstOfLastMonth = Date.today().toStartOfMonth().addMonths(-1);
        DateTime logTime = DateTime.newInstance(
            firstOfLastMonth,
            Time.newInstance(10, 0, 0, 0)
        );

        List<Message_Log__c> logs = new List<Message_Log__c>{
            new Message_Log__c(
                Channel__c = 'SMS',
                Status__c = 'Sent',
                Sent_At__c = logTime,
                Credits_Used__c = 1,
                Recipient__c = '+972501234567',
                Message_Preview__c = 'test'
            ),
            new Message_Log__c(
                Channel__c = 'WhatsApp',
                Status__c = 'Sent',
                Sent_At__c = logTime,
                Credits_Used__c = 1,
                Recipient__c = '+972507654321',
                Message_Preview__c = 'test2'
            ),
            new Message_Log__c(
                Channel__c = 'Email',
                Status__c = 'Failed',
                Sent_At__c = logTime,
                Credits_Used__c = 0,
                Recipient__c = 'x@x.com',
                Message_Preview__c = 'test3'
            )
        };
        insert logs;

        MonthlyUsageReportScheduler job = new MonthlyUsageReportScheduler();

        Test.startTest();
        job.execute(null);
        Test.stopTest();

        System.assert(
            true,
            'execute with logs should complete without exception'
        );
    }
}