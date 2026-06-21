@IsTest
private class BirthdayContactsSchedulerTest {
    private static Integer callCount = 0;

    @IsTest
    static void testExecuteEnqueuesQueueableAndRuns() {
        // Arrange – create a birthday contact so inner job actually does something
        Date today = Date.today();
        Contact cBirthday = new Contact(
            LastName = 'Scheduler Birthday',
            Email = 'scheduler@example.com',
            Birthdate = Date.newInstance(2000, today.month(), today.day())
        );
        insert cBirthday;

        BirthdayContactsSchedulerTest.callCount = 0;
        Test.setMock(HttpCalloutMock.class, new SchedulerCalloutMock());

        // Act
        Test.startTest();
        new BirthdayContactsScheduler().execute(null);
        Test.stopTest();

        // Assert – the Queueable ran and made one callout
        System.assertEquals(
            1,
            BirthdayContactsSchedulerTest.callCount,
            'Expected one callout from the Queueable triggered by the scheduler.'
        );
    }

    @IsTest
    static void testScheduleDailyCreatesScheduledJob() {
        Test.startTest();
        BirthdayContactsScheduler.scheduleDaily(8, 30);
        Test.stopTest();

        // Verify that a scheduled job exists with the expected name
        List<CronTrigger> jobs = [
            SELECT Id, CronExpression, CronJobDetail.Name
            FROM CronTrigger
            WHERE CronJobDetail.Name = 'Birthday Contacts → Make (Daily)'
        ];

        System.assertEquals(
            1,
            jobs.size(),
            'Expected exactly one scheduled job with the configured name.'
        );

        // Optional sanity check on cron expression (minute = 30, hour = 8)
        String expr = jobs[0].CronExpression;
        System.assert(
            expr != null && expr.contains('30') && expr.contains('8'),
            'Cron expression should contain the configured hour and minute.'
        );
    }

    private class SchedulerCalloutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            // Increment top-level static counter
            BirthdayContactsSchedulerTest.callCount++;

            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('OK');
            return res;
        }
    }
}