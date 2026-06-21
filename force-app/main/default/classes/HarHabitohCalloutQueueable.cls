public with sharing class HarHabitohCalloutQueueable implements Queueable, Database.AllowsCallouts {
    String recordId;
    ProFin__Load_Identifier__c loadIdentifier;
    String agentId;
    NotificationPublisher publisher;

    public HarHabitohCalloutQueueable(
        String recordId,
        ProFin__Load_Identifier__c loadIdentifier,
        String agentId,
        NotificationPublisher publisher
    ) {
        this.recordId = recordId;
        this.loadIdentifier = loadIdentifier;
        this.agentId = agentId;
        this.publisher = publisher;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    public void execute(QueueableContext context) {
        List<Finance_Consult__c> financeConsults = [
            SELECT
                Id,
                Name,
                Har_Habitoh_Status__c,
                National_ID_VAT_Number__c,
                Birth_Date__c,
                Issue_Date__c
            FROM Finance_Consult__c
            WHERE Id = :this.recordId
            WITH USER_MODE
        ];

        List<Contact> contacts = [
            SELECT
                Id,
                Name,
                Har_Habitoh_Data_Status__c,
                National_ID__c,
                Birthdate,
                ID_Issue_Date__c
            FROM Contact
            WHERE Id = :this.recordId
            WITH USER_MODE
        ];

        if (!financeConsults.isEmpty()) {
            handleFinanceConsults(
                financeConsults,
                this.recordId,
                loadIdentifier.Id,
                agentId,
                publisher
            );
        }

        if (!contacts.isEmpty()) {
            handleContacts(
                contacts,
                this.recordId,
                loadIdentifier.Id,
                agentId,
                publisher
            );
        }
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    private static void handleFinanceConsults(
        List<Finance_Consult__c> financeConsults,
        String recordId,
        String loadIdentifierId,
        String agentId,
        NotificationPublisher pub
    ) {
        Finance_Consult__c financeConsult = financeConsults[0];
        String financeConsultID = financeConsult.National_ID_VAT_Number__c;
        Date birthDate = financeConsult.Birth_Date__c;
        Date issueDate = financeConsult.Issue_Date__c;

        String formattedBirthDate = '';
        Boolean isChild = false;
        if (birthDate != null) {
            formattedBirthDate = DateTime.newInstance(
                    birthDate.year(),
                    birthDate.month(),
                    birthDate.day()
                )
                .format('dd/MM/yyyy');

            Decimal age = birthDate.daysBetween(System.today());
            if (age < 18) {
                isChild = true;
            }
        }

        String formattedIssueDate = '';
        if (issueDate != null) {
            formattedIssueDate = DateTime.newInstance(
                    issueDate.year(),
                    issueDate.month(),
                    issueDate.day()
                )
                .format('dd/MM/yyyy');
        }

        String url =
            'callout:ProFin__Har_Habituch_API_Getaway/get_policies' +
            '?id=' +
            EncodingUtil.urlEncode(
                (financeConsultID != null) ? financeConsultID : '',
                'UTF-8'
            ) +
            '&name=' +
            EncodingUtil.urlEncode(
                (financeConsult.Name != null) ? financeConsult.Name : '',
                'UTF-8'
            ) +
            '&record_id=' +
            EncodingUtil.urlEncode(
                (financeConsult.Id != null) ? financeConsult.Id : '',
                'UTF-8'
            ) +
            '&birth_date=' +
            EncodingUtil.urlEncode(
                (formattedBirthDate != null) ? formattedBirthDate : '',
                'UTF-8'
            ) +
            '&issue_date=' +
            EncodingUtil.urlEncode(
                (formattedIssueDate != null) ? formattedIssueDate : '',
                'UTF-8'
            ) +
            '&child=' +
            String.valueOf(isChild) +
            '&load_id=' +
            EncodingUtil.urlEncode(
                (loadIdentifierId != null) ? loadIdentifierId : '',
                'UTF-8'
            ) +
            '&agency_id=' +
            EncodingUtil.urlEncode((agentId != null) ? agentId : '', 'UTF-8');

        HttpResponse response = HttpCallout.getHttpCallout(url);

        if (response.getStatusCode() != 200) {
            String error = extractErrorMessage(response);

            List<Load_Identifier__c> loads = [
                SELECT Id, CreatedDate, Load_Status__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifierId
            ];
            System.Debug('loads: ' + loads);

            if (!loads.isEmpty()) {
                Load_Identifier__c load = loads[0];
                load.Load_Status__c = 'Failed';
                load.Status__c = error;
                Database.update(load, false);
                System.Debug('load after update: ' + loads);
            }

            pub.publishNotification(
                'בקשת הר הביטוח נכשלה עבור ' +
                    financeConsult.Name +
                    ' ' +
                    error,
                financeConsult.Id,
                null,
                null
            );
        } else {
            pub.publishNotification(
                'בקשת הר הביטוח התקבלה עבור ' + financeConsult.Name,
                financeConsult.Id,
                null,
                null
            );
        }
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    private static void handleContacts(
        List<Contact> contacts,
        String recordId,
        String loadIdentifierId,
        String agentId,
        NotificationPublisher pub
    ) {
        Contact contact = contacts[0];
        String nationalID = contact.National_ID__c;
        Date birthDate = contact.Birthdate;
        Date issueDate = contact.ID_Issue_Date__c;

        String formattedBirthDate = '';
        Boolean isChild = false;
        if (birthDate != null) {
            formattedBirthDate = DateTime.newInstance(
                    birthDate.year(),
                    birthDate.month(),
                    birthDate.day()
                )
                .format('dd/MM/yyyy');

            Decimal age = birthDate.daysBetween(System.today());
            if (age < 18) {
                isChild = true;
            }
        }
        String formattedIssueDate = '';
        if (issueDate != null) {
            formattedIssueDate = DateTime.newInstance(
                    issueDate.year(),
                    issueDate.month(),
                    issueDate.day()
                )
                .format('dd/MM/yyyy');
        }

        String url =
            'callout:ProFin__Har_Habituch_API_Getaway/get_policies' +
            '?id=' +
            EncodingUtil.urlEncode(
                (nationalID != null) ? nationalID : '',
                'UTF-8'
            ) +
            '&name=' +
            EncodingUtil.urlEncode(
                (contact.Name != null) ? contact.Name : '',
                'UTF-8'
            ) +
            '&record_id=' +
            EncodingUtil.urlEncode(
                (contact.Id != null) ? contact.Id : '',
                'UTF-8'
            ) +
            '&birth_date=' +
            EncodingUtil.urlEncode(
                (formattedBirthDate != null) ? formattedBirthDate : '',
                'UTF-8'
            ) +
            '&issue_date=' +
            EncodingUtil.urlEncode(
                (formattedIssueDate != null) ? formattedIssueDate : '',
                'UTF-8'
            ) +
            '&child=' +
            String.valueOf(isChild) +
            '&load_id=' +
            EncodingUtil.urlEncode(
                (loadIdentifierId != null) ? loadIdentifierId : '',
                'UTF-8'
            ) +
            '&agency_id=' +
            EncodingUtil.urlEncode((agentId != null) ? agentId : '', 'UTF-8');

        HttpResponse response = HttpCallout.getHttpCallout(url);

        if (response.getStatusCode() != 200) {
            String error = extractErrorMessage(response);
            List<Load_Identifier__c> loads = [
                SELECT Id, CreatedDate, Load_Status__c
                FROM Load_Identifier__c
                WHERE Id = :loadIdentifierId
            ];

            if (!loads.isEmpty()) {
                Load_Identifier__c load = loads[0];
                load.Load_Status__c = 'Failed';
                load.Status__c = error;
                Database.update(load, false);
            }
            pub.publishNotification(
                'בקשת הר הביטוח נכשלה עבור ' + contact.Name + ' ' + error,
                contact.Id,
                null,
                null
            );
        } else {
            pub.publishNotification(
                'בקשת הר הביטוח התקבלה עבור ' + contact.Name,
                contact.Id,
                null,
                null
            );
        }
    }

    @TestVisible
    private static String extractErrorMessage(HttpResponse response) {
        String body = response.getBody();
        try {
            Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(
                body
            );
            String message = (String) parsed.get('message');
            if (String.isNotBlank(message)) {
                return message;
            }
        } catch (Exception ignored) {
            // body wasn't JSON, or wasn't a Map — fall through to raw body
        }
        return body;
    }

    public class CustomException extends Exception {
    }
}