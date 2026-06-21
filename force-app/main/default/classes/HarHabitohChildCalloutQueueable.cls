public with sharing class HarHabitohChildCalloutQueueable implements Queueable, Database.AllowsCallouts {
    String contactId;
    ProFin__Load_Identifier__c loadIdentifier;
    NotificationPublisher publisher;
    List<Map<String, String>> children;
    String agentId;

    public HarHabitohChildCalloutQueueable(
        String contactId,
        ProFin__Load_Identifier__c loadIdentifier,
        NotificationPublisher publisher,
        List<Map<String, String>> children,
        String agentId
    ) {
        this.contactId = contactId;
        this.loadIdentifier = loadIdentifier;
        this.publisher = publisher;
        this.children = children;
        this.agentId = agentId;
    }

    public void execute(QueueableContext context) {
        List<Contact> contacts = [
            SELECT Id, Name, National_ID__c, Birthdate, ID_Issue_Date__c
            FROM Contact
            WHERE Id = :this.contactId
            WITH USER_MODE
        ];
        if (contacts.isEmpty()) return;
        Contact contact = contacts[0];

        Map<String, Object> payload = new Map<String, Object>{
            'idNumber' => contact.National_ID__c,
            'birthDate' => formatDate(contact.Birthdate),
            'full_name' => contact.Name,
            'issueDate' => formatDate(contact.ID_Issue_Date__c),
            'children' => this.children
        };
        if (String.isNotBlank(this.agentId)) {
            payload.put('agency_id', this.agentId);
        }

        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:ProFin__Har_Habituch_API_Getaway/get_child_insurance');
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(payload));

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() != 200) {
            String error = extractErrorMessage(res);
            List<Load_Identifier__c> loads = [
                SELECT Id, Load_Status__c, Status__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifier.Id
            ];
            if (!loads.isEmpty()) {
                loads[0].Load_Status__c = 'Failed';
                loads[0].Status__c = error;
                Database.update(loads[0], false);
            }
            publisher.publishNotification(
                'בקשת הר ביטוח לילד נכשלה עבור ' + contact.Name + ' ' + error,
                contact.Id,
                null,
                null
            );
        } else {
            publisher.publishNotification(
                'בקשת הר ביטוח לילד התקבלה עבור ' + contact.Name,
                contact.Id,
                null,
                null
            );
        }
    }

    private static String formatDate(Date d) {
        if (d == null) return '';
        return DateTime.newInstance(d.year(), d.month(), d.day()).format('dd/MM/yyyy');
    }

    @TestVisible
    private static String extractErrorMessage(HttpResponse response) {
        String body = response.getBody();
        try {
            Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(body);
            String message = (String) parsed.get('message');
            if (String.isNotBlank(message)) return message;
        } catch (Exception ignored) {
        }
        return body;
    }
}