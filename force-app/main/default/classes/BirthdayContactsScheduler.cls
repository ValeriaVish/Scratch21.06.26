global with sharing class BirthdayContactsScheduler implements Schedulable {
    global void execute(SchedulableContext sc) {
        System.enqueueJob(new BirthdayContactsToMakeJob());
    }

    public static void scheduleDaily(Integer hour, Integer minute) {
        String cron = String.format(
            '0 {0} {1} * * ?',
            new List<String>{ String.valueOf(minute), String.valueOf(hour) }
        );

        System.schedule(
            'Birthday Contacts → Make (Daily)',
            cron,
            new BirthdayContactsScheduler()
        );
    }
}