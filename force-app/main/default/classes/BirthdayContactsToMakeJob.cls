public class BirthdayContactsToMakeJob implements Queueable, Database.AllowsCallouts {
    @TestVisible
    static String NAMED_CREDENTIAL_NAME = 'ProFin__Contacts_Birthday_Webhook';

    public void execute(QueueableContext context) {
        Date today = Date.today();
        Integer month = today.month();
        Integer day = today.day();

        List<Contact> birthdayContacts = [
            SELECT Id, FirstName, LastName, Email, Birthdate, MobilePhone
            FROM Contact
            WHERE
                Birthdate != NULL
                AND CALENDAR_MONTH(Birthdate) = :month
                AND DAY_IN_MONTH(Birthdate) = :day
        ];

        if (birthdayContacts.isEmpty()) {
            return;
        }

        List<Map<String, Object>> contactPayload = new List<Map<String, Object>>();
        for (Contact c : birthdayContacts) {
            contactPayload.add(
                new Map<String, Object>{
                    'Id' => c.Id,
                    'FirstName' => c.FirstName,
                    'LastName' => c.LastName,
                    'MobilePhone' => c.MobilePhone,
                    'Email' => c.Email,
                    'Birthdate' => String.valueOf(c.Birthdate)
                }
            );
        }

        Map<String, Object> rootPayload = new Map<String, Object>{
            'runDate' => String.valueOf(today),
            'contactCount' => birthdayContacts.size(),
            'contacts' => contactPayload
        };
        System.Debug('rootPayload: ' + rootPayload);

        HttpRequest req = new HttpRequest();
        req.setMethod('POST');
        req.setEndpoint('callout:' + NAMED_CREDENTIAL_NAME);
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(rootPayload));

        Http http = new Http();
        try {
            HTTPResponse res = http.send(req);
            System.Debug('res: ' + res);
            if (res.getStatusCode() >= 400) {
                System.debug(
                    LoggingLevel.ERROR,
                    'Make webhook error: ' +
                        res.getStatusCode() +
                        ' - ' +
                        res.getBody()
                );
            }
        } catch (Exception ex) {
            System.debug(
                LoggingLevel.ERROR,
                'Exception calling Make webhook: ' + ex.getMessage()
            );
        }
    }
}