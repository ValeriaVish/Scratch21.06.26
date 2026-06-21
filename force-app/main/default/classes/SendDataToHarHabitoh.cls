public with sharing class SendDataToHarHabitoh {
    @AuraEnabled
    public static void sendDataToHarHabitoh(String recordId) {
        try {
            NotificationPublisher pub = new NotificationPublisher(
                'BatchNotification'
            );

            ProFin__Load_Identifier__c loadIdentifier = new ProFin__Load_Identifier__c();
            loadIdentifier.ProFin__Mode__c = 'Automatic';
            Database.insert(loadIdentifier, false);
            Id userId = UserInfo.getUserId();

            List<User> users = [
                SELECT
                    Id,
                    Name,
                    firstName,
                    lastName,
                    Agency_Vat_Number__c,
                    Mislaka_City__c,
                    Mislaka_Street__c,
                    Mislaka_House_Number__c,
                    Zip_Code__c,
                    Events_Use_Vat__c,
                    Company__c,
                    Mislaka_Phone__c
                FROM User
                WHERE Id = :userId
                LIMIT 1
            ];
            User user;
            if (!users.isEmpty()) {
                user = users[0];
                if (user.Agency_Vat_Number__c == null) {
                    pub.publishNotification(
                        'שגיאה בהפקת הר הביטוח חסר מזהה סוכנות' +
                        user.Agency_Vat_Number__c,
                        user.Id,
                        null,
                        user.Id
                    );
                    return;
                }
            } else {
                pub.publishNotification(
                    'שגיאה בהפקת הר הביטוח סוכן לא קיים במערכת' + user,
                    null,
                    null,
                    null
                );
            }

            List<Finance_Consult__c> financeConsults = [
                SELECT Id, Har_Habitoh_Status__c, Name
                FROM Finance_Consult__c
                WHERE Id = :recordId
                WITH USER_MODE
            ];

            List<Contact> contacts = [
                SELECT Id, Har_Habitoh_Data_Status__c, Name
                FROM Contact
                WHERE Id = :recordId
                WITH USER_MODE
            ];

            if (financeConsults.size() > 0) {
                Finance_Consult__c financeConsult = financeConsults[0];
                financeConsult.Har_Habitoh_Status__c = 'Pending';
                update as user financeConsult;
                pub.publishNotification(
                    'תהליך הר הביטוח החל עבור ' + financeConsult.Name,
                    financeConsult.Id,
                    null,
                    userId
                );
                System.enqueueJob(
                    new HarHabitohCalloutQueueable(
                        recordId,
                        loadIdentifier,
                        user.Agency_Vat_Number__c,
                        pub
                    )
                );
            }

            if (contacts.size() > 0) {
                Contact contact = contacts[0];

                contact.Har_Habitoh_Data_Status__c = 'Pending';
                update as user contact;
                pub.publishNotification(
                    'תהליך הר הביטוח החל עבור ' + contact.Name,
                    loadIdentifier.Id,
                    null,
                    userId
                );
                System.enqueueJob(
                    new HarHabitohCalloutQueueable(
                        recordId,
                        loadIdentifier,
                        user.Agency_Vat_Number__c,
                        pub
                    )
                );
            }
        } catch (Exception e) {
            System.Debug(e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }

    private class CustomException extends Exception {
    }
}