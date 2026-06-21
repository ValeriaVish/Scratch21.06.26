public with sharing class HarHabitohController {
    @TestVisible
    static Boolean forceException = false;

    @AuraEnabled
    public static void sendDataToHarHabitoh(String recordId) {
        try {
            if (forceException) {
                throw new CustomException(
                    'Forced exception: sendDataToHarHabitoh(String)'
                );
            }
            NotificationPublisher pub = new NotificationPublisher(
                'Productive_B2B'
            );
            User user;
            String agentId;
            Id userId = UserInfo.getUserId();

            Id HarHabituchRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habituch')
                .getRecordTypeId();

            List<User> users = [
                SELECT
                    Id,
                    Name,
                    firstName,
                    lastName,
                    Agency_Vat_Number__c,
                    HB_Agent_ID__c,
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

            if (!users.isEmpty()) {
                user = users[0];
                agentId = getHarHabituchAgentId(user);
                if (String.isBlank(agentId)) {
                    pub.publishNotification(
                        'שגיאה בהפקת הר הביטוח: למשתמש ' +
                            user.Name +
                            ' חסר ערך בשדה "תז סוכן הר הביטוח"',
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
                    UserInfo.getUserId()
                );
            }

            List<Finance_Consult__c> financeConsults = [
                SELECT Id, Name, Har_Habitoh_Status__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
                WITH USER_MODE
            ];

            List<Contact> contacts = [
                SELECT Id, Name, Har_Habitoh_Data_Status__c
                FROM Contact
                WHERE Id = :recordId
                WITH USER_MODE
            ];

            if (financeConsults.size() > 0) {
                Finance_Consult__c financeConsult = financeConsults[0];
                List<Load_Identifier__c> existLogs = [
                    SELECT
                        Id,
                        Mode__c,
                        CreatedDate,
                        Load_Status__c,
                        RecordTypeId,
                        Potential__c
                    FROM Load_Identifier__c
                    WHERE
                        Potential__c = :recordId
                        AND RecordTypeId = :HarHabituchRecordTypeId
                        AND Load_Status__c = 'Waiting For Data'
                        AND Mode__c = 'Automatic'
                        AND CreatedDate = THIS_MONTH
                    WITH USER_MODE
                ];

                if (!existLogs.isEmpty()) {
                    pub.publishNotification(
                        'קיימת ללקוח כבר בקשה בתהליך',
                        existLogs[0].Id,
                        null,
                        user.Id
                    );
                    return;
                }

                Load_Identifier__c loadIdentifier = new Load_Identifier__c();
                loadIdentifier.Mode__c = 'Automatic';
                loadIdentifier.Load_Status__c = 'Waiting For Data';
                loadIdentifier.RecordTypeId = HarHabituchRecordTypeId;
                loadIdentifier.Potential__c = financeConsult.Id;
                Database.insert(loadIdentifier, false);

                financeConsult.Har_Habitoh_Status__c = 'Pending';
                update as user financeConsult;
                System.enqueueJob(
                    new HarHabitohCalloutQueueable(
                        recordId,
                        loadIdentifier,
                        agentId,
                        pub
                    )
                );
            }

            if (contacts.size() > 0) {
                Contact contact = contacts[0];

                List<Load_Identifier__c> existLogs = [
                    SELECT
                        Id,
                        Mode__c,
                        CreatedDate,
                        Load_Status__c,
                        RecordTypeId,
                        Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE
                        Insured_Person__c = :recordId
                        AND RecordTypeId = :HarHabituchRecordTypeId
                        AND Load_Status__c = 'Waiting For Data'
                        AND Mode__c = 'Automatic'
                        AND CreatedDate = THIS_MONTH
                    WITH USER_MODE
                ];

                if (!existLogs.isEmpty()) {
                    pub.publishNotification(
                        'קיימת ללקוח כבר בקשה בתהליך',
                        existLogs[0].Id,
                        null,
                        user.Id
                    );
                    return;
                }

                Load_Identifier__c loadIdentifier = new Load_Identifier__c();
                loadIdentifier.Mode__c = 'Automatic';
                loadIdentifier.Load_Status__c = 'Waiting For Data';
                loadIdentifier.RecordTypeId = HarHabituchRecordTypeId;
                loadIdentifier.Insured_Person__c = contact.Id;
                Database.insert(loadIdentifier, false);

                contact.Har_Habitoh_Data_Status__c = 'Pending';
                update as user contact;
                System.enqueueJob(
                    new HarHabitohCalloutQueueable(
                        recordId,
                        loadIdentifier,
                        agentId,
                        pub
                    )
                );
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static Boolean hasPendingHarHabitohRequest(String recordId) {
        // Single source of truth: the log table (Load_Identifier__c). The status
        // fields on Contact/Finance_Consult can get stuck as "Pending" when a
        // prior request never received a completion event, so we deliberately do
        // NOT consult them here.
        Id hbRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
            .get('Har_Habituch')
            .getRecordTypeId();
        List<Load_Identifier__c> pending = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE
                RecordTypeId = :hbRtId
                AND Load_Status__c = 'Waiting For Data'
                AND (Potential__c = :recordId
                OR Insured_Person__c = :recordId)
            LIMIT 1
        ];
        return !pending.isEmpty();
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Boolean> checkPowerOfAttorney(String recordId) {
        Map<String, Boolean> result = new Map<String, Boolean>();
        Boolean contactPWA;
        Boolean financePWA;
        try {
            if (forceException) {
                throw new CustomException(
                    'Forced exception: checkPowerOfAttorney'
                );
            }
            List<Request_Log__c> contactRequestLog = [
                SELECT ID
                FROM Request_Log__c
                WHERE
                    Insured_Person__c = :recordId
                    AND Power_Of_Attorney_Type__c = '4'
                    AND Signing_Document_Status__c = 'Signed'
                //AND Signing_Document_Status__c = 'Signed'
            ];

            List<Request_Log__c> financeRequestLog = [
                SELECT ID
                FROM Request_Log__c
                WHERE
                    Potential_Policy__c = :recordId
                    AND Power_Of_Attorney_Type__c = '4'
                    AND Signing_Document_Status__c = 'Signed'
                //AND Signing_Document_Status__c = 'Signed'
            ];

            List<Contact> contacts = [
                SELECT Id, Name, Client_Approved_POA_by_Phone__c
                FROM Contact
                WHERE Id = :recordId
            ];

            List<Finance_Consult__c> finances = [
                SELECT Id, Name, Client_Approved_POA_by_Phone__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
            ];

            if (contacts.size() > 0) {
                Contact contact = contacts[0];
                if (contact.Client_Approved_POA_by_Phone__c == true) {
                    contactPWA = true;
                }
            }

            if (finances.size() > 0) {
                Finance_Consult__c finance = finances[0];
                if (finance.Client_Approved_POA_by_Phone__c == true) {
                    financePWA = true;
                }
            }

            if (contactRequestLog.size() > 0) {
                contactPWA = true;
            }
            if (financeRequestLog.size() > 0) {
                financePWA = true;
            }

            // Populate the result map
            result.put('contactPWA', contactPWA);
            result.put('financePWA', financePWA);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
        return result;
    }

    @InvocableMethod(
        label='Send Har Habituch'
        description='Send Har Habituch request.'
    )
    public static void sendDataToHarHabitoh(List<Request> requests) {
        try {
            if (forceException) {
                throw new CustomException(
                    'Forced exception: sendDataToHarHabitoh(List<Request>)'
                );
            }

            NotificationPublisher pub = new NotificationPublisher(
                'Productive_B2B'
            );
            User user;
            String agentId;
            Id userId = UserInfo.getUserId();
            List<User> users = [
                SELECT
                    Id,
                    Name,
                    firstName,
                    lastName,
                    Agency_Vat_Number__c,
                    HB_Agent_ID__c,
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

            if (!users.isEmpty()) {
                user = users[0];
                agentId = getHarHabituchAgentId(user);
                if (String.isBlank(agentId)) {
                    pub.publishNotification(
                        'שגיאה בהפקת הר הביטוח: למשתמש ' +
                            user.Name +
                            ' חסר ערך בשדה "תז סוכן הר הביטוח"',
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
                    UserInfo.getUserId()
                );
                return;
            }

            Id HarHabituchRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habituch')
                .getRecordTypeId();

            Id recordId = requests[0].recordId;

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

                List<Load_Identifier__c> existLogs = [
                    SELECT
                        Id,
                        Mode__c,
                        CreatedDate,
                        Load_Status__c,
                        RecordTypeId,
                        Potential__c
                    FROM Load_Identifier__c
                    WHERE
                        Potential__c = :recordId
                        AND RecordTypeId = :HarHabituchRecordTypeId
                        AND Load_Status__c = 'Waiting For Data'
                        AND Mode__c = 'Automatic'
                        AND CreatedDate = THIS_MONTH
                    WITH USER_MODE
                ];
                if (!existLogs.isEmpty()) {
                    pub.publishNotification(
                        'קיימת ללקוח כבר בקשה בתהליך',
                        existLogs[0].Id,
                        null,
                        user.Id
                    );
                    return;
                }

                Load_Identifier__c loadIdentifier = new Load_Identifier__c();
                loadIdentifier.Mode__c = 'Automatic';
                loadIdentifier.Load_Status__c = 'Waiting For Data';
                loadIdentifier.RecordTypeId = HarHabituchRecordTypeId;
                loadIdentifier.Potential__c = financeConsult.Id;

                Database.insert(loadIdentifier, false);

                financeConsult.Har_Habitoh_Status__c = 'Pending';
                update as user financeConsult;

                System.enqueueJob(
                    new HarHabitohCalloutQueueable(
                        recordId,
                        loadIdentifier,
                        agentId,
                        pub
                    )
                );
            }

            if (contacts.size() > 0) {
                Contact contact = contacts[0];

                List<Load_Identifier__c> existLogs = [
                    SELECT
                        Id,
                        Mode__c,
                        CreatedDate,
                        Load_Status__c,
                        RecordTypeId,
                        Insured_Person__c
                    FROM Load_Identifier__c
                    WHERE
                        Insured_Person__c = :recordId
                        AND RecordTypeId = :HarHabituchRecordTypeId
                        AND Load_Status__c = 'Waiting For Data'
                        AND Mode__c = 'Automatic'
                        AND CreatedDate = THIS_MONTH
                    WITH USER_MODE
                ];

                if (!existLogs.isEmpty()) {
                    pub.publishNotification(
                        'קיימת ללקוח כבר בקשה בתהליך',
                        existLogs[0].Id,
                        null,
                        user.Id
                    );
                    return;
                }

                Load_Identifier__c loadIdentifier = new Load_Identifier__c();
                loadIdentifier.Mode__c = 'Automatic';
                loadIdentifier.Load_Status__c = 'Waiting For Data';
                loadIdentifier.RecordTypeId = HarHabituchRecordTypeId;
                loadIdentifier.Insured_Person__c = contact.Id;
                Database.insert(loadIdentifier, false);

                contact.Har_Habitoh_Data_Status__c = 'Pending';
                update as user contact;

                System.enqueueJob(
                    new HarHabitohCalloutQueueable(
                        recordId,
                        loadIdentifier,
                        agentId,
                        pub
                    )
                );
            }
        } catch (Exception e) {
            System.Debug(e);
            throw new AuraHandledException(e.getMessage());
        }
    }

    @TestVisible
    private static String getHarHabituchAgentId(User currentUser) {
        if (currentUser == null || String.isBlank(currentUser.HB_Agent_ID__c)) {
            return null;
        }
        return currentUser.HB_Agent_ID__c.trim();
    }

    @AuraEnabled
    public static void sendChildInsuranceRequest(String parentContactId, String childrenJson) {
        try {
            NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

            List<User> users = [SELECT Id, HB_Agent_ID__c FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            String agentId = (!users.isEmpty() && String.isNotBlank(users[0].HB_Agent_ID__c))
                ? users[0].HB_Agent_ID__c.trim()
                : null;

            List<Contact> parents = [
                SELECT Id, Name, LastName, National_ID__c, Birthdate, ID_Issue_Date__c, Household__c
                FROM Contact WHERE Id = :parentContactId WITH USER_MODE
            ];
            if (parents.isEmpty()) throw new AuraHandledException('איש קשר לא נמצא');
            Contact parent = parents[0];

            if (String.isBlank(agentId)) {
                throw new AuraHandledException('לא ניתן לשלוח בקשה — חסר מספר סוכן (HB Agent ID) למשתמש הנוכחי');
            }

            List<String> missingFields = new List<String>();
            if (String.isBlank(parent.National_ID__c)) missingFields.add('ת.ז');
            if (parent.Birthdate == null) missingFields.add('תאריך לידה');
            if (parent.ID_Issue_Date__c == null) missingFields.add('תאריך הנפקת ת.ז');
            if (!missingFields.isEmpty()) {
                throw new AuraHandledException(
                    'לא ניתן לשלוח בקשה — שדות חובה חסרים באיש הקשר: ' + String.join(missingFields, ', ')
                );
            }

            List<Object> rawChildren = (List<Object>) JSON.deserializeUntyped(childrenJson);
            if (rawChildren == null || rawChildren.isEmpty()) {
                throw new AuraHandledException('נא להזין לפחות ילד אחד');
            }

            Id harHabituchRtId = SObjectType.Load_Identifier__c
                .getRecordTypeInfosByDeveloperName()
                .get('Har_Habituch')
                .getRecordTypeId();

            List<Map<String, String>> childrenForPayload = new List<Map<String, String>>();

            for (Object rawChild : rawChildren) {
                Map<String, Object> childMap = (Map<String, Object>) rawChild;
                String idNumber = (String) childMap.get('idNumber');
                String birthDateStr = (String) childMap.get('birthDate');
                String fullName = (String) childMap.get('fullName');
                if (String.isBlank(idNumber) || String.isBlank(birthDateStr)) continue;

                Contact childContact = findOrCreateChildContact(idNumber, birthDateStr, fullName, parent);
                ensureFamilyMemberLink(parent.Id, childContact.Id, fullName);

                Load_Identifier__c childLoad = new Load_Identifier__c(
                    Mode__c = 'Automatic',
                    Load_Status__c = 'Waiting For Data',
                    RecordTypeId = harHabituchRtId,
                    Insured_Person__c = childContact.Id
                );
                Database.insert(childLoad, false);

                Date bd = Date.valueOf(birthDateStr);
                String formattedDate = DateTime.newInstance(bd.year(), bd.month(), bd.day())
                    .format('dd/MM/yyyy');

                childrenForPayload.add(new Map<String, String>{
                    'idNumber' => idNumber,
                    'birthDate' => formattedDate,
                    'record_id' => childContact.Id,
                    'load_id' => childLoad.Id
                });
            }

            if (childrenForPayload.isEmpty()) {
                throw new AuraHandledException('לא נמצאו ילדים תקינים לשליחה');
            }

            Load_Identifier__c parentLoad = new Load_Identifier__c(
                Mode__c = 'Automatic',
                Load_Status__c = 'Waiting For Data',
                RecordTypeId = harHabituchRtId,
                Insured_Person__c = parent.Id
            );
            Database.insert(parentLoad, false);

            System.enqueueJob(
                new HarHabitohChildCalloutQueueable(parentContactId, parentLoad, pub, childrenForPayload, agentId)
            );
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    private static Contact findOrCreateChildContact(String idNumber, String birthDateStr, String fullName, Contact parent) {
        List<Contact> existing = [
            SELECT Id FROM Contact WHERE National_ID__c = :idNumber WITH USER_MODE LIMIT 1
        ];
        if (!existing.isEmpty()) return existing[0];

        String lastName = String.isNotBlank(fullName)
            ? fullName
            : (String.isNotBlank(parent.LastName) ? parent.LastName : parent.Name);

        Date bd = Date.valueOf(birthDateStr);
        Contact child = new Contact(
            LastName = lastName,
            National_ID__c = idNumber,
            Birthdate = bd,
            Household__c = parent.Household__c
        );
        insert child;
        return child;
    }

    private static void ensureFamilyMemberLink(Id parentId, Id childId, String childFullName) {
        List<Family_Member__c> existing = [
            SELECT Id FROM Family_Member__c
            WHERE Client__c = :parentId AND Client_Family_Member__c = :childId
            WITH USER_MODE LIMIT 1
        ];
        if (!existing.isEmpty()) return;

        String lastName = String.isNotBlank(childFullName) ? childFullName : 'ילד';
        insert new Family_Member__c(
            Client__c = parentId,
            Client_Family_Member__c = childId,
            Relation_Type__c = 'Parent-Child',
            Last_Name__c = lastName
        );
    }

    @AuraEnabled
    public static Boolean hasPendingChildInsuranceRequest(String recordId) {
        Id hbRtId = Schema.SObjectType.Load_Identifier__c
            .getRecordTypeInfosByDeveloperName()
            .get('Har_Habituch')
            .getRecordTypeId();
        List<Load_Identifier__c> pending = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE
                RecordTypeId = :hbRtId
                AND Load_Status__c = 'Waiting For Data'
                AND Mode__c = 'Automatic'
                AND Insured_Person__c = :recordId
            LIMIT 1
        ];
        return !pending.isEmpty();
    }

    public class Request {
        @InvocableVariable(required=true)
        public Id recordId;
    }

    private class CustomException extends Exception {
    }
}