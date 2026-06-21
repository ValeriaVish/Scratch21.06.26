public class MonthlyUsageReportScheduler implements Schedulable {
    // Schedule string for first day of each month at 08:00:
    //   '0 0 8 1 * ?'
    public static final String CRON_EXPRESSION = '0 0 8 1 * ?';
    public static final String JOB_NAME = 'Monthly Messaging Usage Report';

    public void execute(SchedulableContext ctx) {
        // Replenish credits first, then send the report for last month
        MessagingService.resetMonthlyCredits();

        Messaging_Settings__c settings = Messaging_Settings__c.getOrgDefaults();
        if (
            settings == null || String.isBlank(settings.Admin_Contact_Email__c)
        ) {
            return;
        }

        // Count messages sent in the previous calendar month, by channel
        Date firstOfThisMonth = Date.today().toStartOfMonth();
        Date firstOfLastMonth = firstOfThisMonth.addMonths(-1);

        List<AggregateResult> results = [
            SELECT
                Channel__c chan,
                Status__c stat,
                COUNT(Id) total,
                SUM(Credits_Used__c) credits
            FROM Message_Log__c
            WHERE
                Sent_At__c >= :DateTime.newInstance(
                    firstOfLastMonth,
                    Time.newInstance(0, 0, 0, 0)
                )
                AND Sent_At__c < :DateTime.newInstance(
                    firstOfThisMonth,
                    Time.newInstance(0, 0, 0, 0)
                )
            GROUP BY Channel__c, Status__c
        ];

        if (results.isEmpty()) {
            return;
        }

        String reportMonth =
            String.valueOf(firstOfLastMonth.month()) +
            '/' +
            String.valueOf(firstOfLastMonth.year());

        // Build HTML table
        String tableRows = '';
        Integer totalSent = 0;
        Integer totalFailed = 0;
        Integer totalCredits = 0;
        for (AggregateResult ar : results) {
            String channel = (String) ar.get('chan');
            String status = (String) ar.get('stat');
            Integer count = ((Decimal) ar.get('total')).intValue();
            Integer credits = ar.get('credits') != null
                ? ((Decimal) ar.get('credits')).intValue()
                : 0;
            tableRows +=
                '<tr><td>' +
                channel +
                '</td><td>' +
                status +
                '</td><td>' +
                count +
                '</td><td>' +
                credits +
                '</td></tr>';
            if (status == 'Sent') {
                totalSent += count;
                totalCredits += credits;
            } else {
                totalFailed += count;
            }
        }

        Integer smsRemaining = settings.SMS_Credits_Remaining__c != null
            ? settings.SMS_Credits_Remaining__c.intValue()
            : 0;
        Integer waRemaining = settings.WhatsApp_Credits_Remaining__c != null
            ? settings.WhatsApp_Credits_Remaining__c.intValue()
            : 0;
        Integer smsAlloc = settings.SMS_Monthly_Allocation__c != null
            ? settings.SMS_Monthly_Allocation__c.intValue()
            : 0;
        Integer waAlloc = settings.WhatsApp_Monthly_Allocation__c != null
            ? settings.WhatsApp_Monthly_Allocation__c.intValue()
            : 0;

        String html =
            '<html><body dir="rtl">' +
            '<h2>דוח ניצול הודעות — ' +
            reportMonth +
            '</h2>' +
            '<table border="1" cellpadding="5" cellspacing="0">' +
            '<thead><tr><th>ערוץ</th><th>סטטוס</th><th>כמות</th><th>קרדיטים</th></tr></thead>' +
            '<tbody>' +
            tableRows +
            '</tbody>' +
            '<tfoot>' +
            '<tr><td colspan="2"><strong>סה"כ נשלחו</strong></td><td>' +
            totalSent +
            '</td><td>' +
            totalCredits +
            '</td></tr>' +
            '<tr><td colspan="2"><strong>סה"כ נכשלו</strong></td><td>' +
            totalFailed +
            '</td><td>0</td></tr>' +
            '</tfoot>' +
            '</table>' +
            '<p>קרדיטי SMS שנותרו: <strong>' +
            smsRemaining +
            '</strong>' +
            (smsAlloc > 0 ? ' (הקצאה חודשית: ' + smsAlloc + ')' : '') +
            '</p>' +
            '<p>קרדיטי WhatsApp שנותרו: <strong>' +
            waRemaining +
            '</strong>' +
            (waAlloc > 0 ? ' (הקצאה חודשית: ' + waAlloc + ')' : '') +
            '</p>' +
            '</body></html>';

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(
            new List<String>{ settings.Admin_Contact_Email__c }
        );
        mail.setSubject('דוח ניצול הודעות - ' + reportMonth);
        mail.setHtmlBody(html);
        mail.setSaveAsActivity(false);
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
    }

    // Helper: schedule or re-schedule the job
    public static void schedule() {
        // Remove existing job if present
        for (CronTrigger ct : [
            SELECT Id
            FROM CronTrigger
            WHERE CronJobDetail.Name = :JOB_NAME
        ]) {
            System.abortJob(ct.Id);
        }
        System.schedule(
            JOB_NAME,
            CRON_EXPRESSION,
            new MonthlyUsageReportScheduler()
        );
    }
}