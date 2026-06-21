public with sharing class PowerOfAttorneyLwcController {
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getContactData(String recordId) {
        Map<String, Object> result = new Map<String, Object>();

        // Determine record type (Contact or Finance_Consult)
        String objectType = Id.valueOf(recordId)
            .getSObjectType()
            .getDescribe()
            .getName();
        result.put('objectType', objectType);

        if (objectType == 'Contact') {
            Contact c = [
                SELECT
                    Id,
                    Name,
                    FirstName,
                    LastName,
                    National_ID__c,
                    MobilePhone,
                    Email,
                    Birthdate,
                    ID_Issue_Date__c
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ];
            result.put('name', c.Name);
            result.put('nationalId', c.National_ID__c);
            result.put('mobilePhone', c.MobilePhone);
            result.put('email', c.Email);
            result.put('hasBirthdate', c.Birthdate != null);
            result.put('hasIdIssueDate', c.ID_Issue_Date__c != null);
        } else if (objectType.contains('Finance_Consult')) {
            Finance_Consult__c fc = [
                SELECT
                    Id,
                    Name,
                    First_Name__c,
                    Last_Name__c,
                    National_ID_VAT_Number__c,
                    Mobile_Phone__c,
                    Email__c,
                    Birth_Date__c,
                    Issue_Date__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            result.put('name', fc.Name);
            result.put('nationalId', fc.National_ID_VAT_Number__c);
            result.put('mobilePhone', fc.Mobile_Phone__c);
            result.put('email', fc.Email__c);
            result.put('hasBirthdate', fc.Birth_Date__c != null);
            result.put('hasIdIssueDate', fc.Issue_Date__c != null);
        }

        // Check existing request logs (which nispah already sent)
        Id signingRtId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Signing_Documents')
            .getRecordTypeId();

        List<Request_Log__c> logs = [
            SELECT
                Id,
                Power_Of_Attorney_Type__c,
                Signing_Document_Status__c,
                Envelope_ID__c,
                Document_Link__c,
                CreatedDate,
                Send_via_SMS__c,
                Send_via_WhatsApp__c,
                Send_via_Email__c
            FROM Request_Log__c
            WHERE
                RecordTypeId = :signingRtId
                AND (Insured_Person__c = :recordId
                OR Potential_Policy__c = :recordId)
            ORDER BY CreatedDate DESC
        ];

        Boolean nispahAExists = false;
        Boolean nispahBExists = false;
        Boolean nispahEExists = false;
        Boolean nispahASent = false;
        Boolean nispahBSent = false;
        Boolean nispahESent = false;
        Boolean smsSent = false;
        Boolean whatsappSent = false;
        String documentLink = '';
        Datetime documentDate;

        for (Request_Log__c log : logs) {
            Boolean logSent =
                log.Send_via_SMS__c == true ||
                log.Send_via_WhatsApp__c == true ||
                log.Send_via_Email__c == true;

            if (log.Power_Of_Attorney_Type__c == '2') {
                nispahAExists = true;
                if (logSent)
                    nispahASent = true;
            }
            if (log.Power_Of_Attorney_Type__c == '3') {
                nispahBExists = true;
                if (logSent)
                    nispahBSent = true;
            }
            if (log.Power_Of_Attorney_Type__c == '4') {
                nispahEExists = true;
                if (logSent)
                    nispahESent = true;
            }
            if (log.Send_via_SMS__c == true)
                smsSent = true;
            if (log.Send_via_WhatsApp__c == true)
                whatsappSent = true;
            if (
                String.isNotBlank(log.Document_Link__c) &&
                String.isBlank(documentLink)
            ) {
                documentLink = log.Document_Link__c;
                documentDate = log.CreatedDate;
            }
        }

        result.put('nispahAExists', nispahAExists);
        result.put('nispahBExists', nispahBExists);
        result.put('nispahEExists', nispahEExists);
        result.put('nispahASent', nispahASent);
        result.put('nispahBSent', nispahBSent);
        result.put('nispahESent', nispahESent);
        result.put('smsSent', smsSent);
        result.put('whatsappSent', whatsappSent);
        result.put('documentLink', documentLink);
        result.put('documentDate', documentDate);
        result.put('requestLogs', logs);

        // Get family members
        List<Family_Member__c> familyMembers;
        if (objectType == 'Contact') {
            familyMembers = [
                SELECT Id, Name, National_ID__c
                FROM Family_Member__c
                WHERE Client_Family_Member__c = :recordId
            ];
        } else {
            familyMembers = [
                SELECT Id, Name, National_ID__c
                FROM Family_Member__c
                WHERE Lead__c = :recordId
            ];
        }
        result.put('familyMembers', familyMembers);
        result.put('hasFamilyMembers', !familyMembers.isEmpty());

        return result;
    }

    @AuraEnabled
    public static Map<String, Object> sendPowerOfAttorney(
        String recordId,
        Boolean nispahA,
        Boolean nispahB,
        Boolean nispahC,
        Boolean whatsapp,
        Boolean sms,
        Boolean email,
        List<String> familyMemberIds,
        String agencyId,
        Boolean linkOnly
    ) {
        Map<String, Object> result = new Map<String, Object>();

        try {
            if (
                (sms == true || whatsapp == true) &&
                !MessagingService.hasCredits(sms == true, whatsapp == true)
            ) {
                result.put('success', false);
                result.put(
                    'error',
                    'לא ניתן להשלים את הפעולה, אין מספיק קרדיטים בבנק הואטסאפ או הסמס במערכת. אנא פנה למנהל המערכת.'
                );
                return result;
            }

            List<Family_Member__c> familyMembers = new List<Family_Member__c>();
            if (familyMemberIds != null && !familyMemberIds.isEmpty()) {
                familyMembers = [
                    SELECT Id, Name, National_ID__c
                    FROM Family_Member__c
                    WHERE Id IN :familyMemberIds
                ];
            }

            PowerOfAttorneyService.Request req = new PowerOfAttorneyService.Request();
            req.recordId = recordId;
            req.nispahA = nispahA;
            req.nispahB = nispahB;
            req.nispahC = nispahC;
            req.whatsapp = whatsapp;
            req.sms = sms;
            req.email = email;
            req.familyMembers = familyMembers;
            req.userId = UserInfo.getUserId();
            req.agencyId = agencyId;
            req.linkOnly = linkOnly;

            PowerOfAttorneyService.sendPowerOfAttorneyTemplates(
                new List<PowerOfAttorneyService.Request>{ req }
            );

            result.put('success', true);
            result.put('message', 'ייפוי הכוח נשלח בהצלחה');
        } catch (Exception e) {
            result.put('success', false);
            result.put('error', e.getMessage());
        }

        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getRequestLogs(String recordId) {
        Id signingRtId = Schema.SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Signing_Documents')
            .getRecordTypeId();

        List<Request_Log__c> logs = [
            SELECT
                Id,
                Name,
                Signing_Document_Status__c,
                Power_Of_Attorney_Type__c,
                Document_Link__c,
                Envelope_ID__c,
                CreatedDate,
                LastModifiedDate,
                Send_via_Email__c,
                Send_via_WhatsApp__c,
                Send_via_SMS__c
            FROM Request_Log__c
            WHERE
                RecordTypeId = :signingRtId
                AND (Insured_Person__c = :recordId
                OR Potential_Policy__c = :recordId)
            ORDER BY CreatedDate DESC
            LIMIT 20
        ];

        List<Map<String, Object>> result = new List<Map<String, Object>>();
        for (Request_Log__c log : logs) {
            Map<String, Object> m = new Map<String, Object>();
            m.put('Id', log.Id);
            m.put('Name', log.Name);
            m.put('status', log.Signing_Document_Status__c);
            m.put('type', log.Power_Of_Attorney_Type__c);
            m.put('documentLink', log.Document_Link__c);
            m.put('email', log.Send_via_Email__c == true);
            m.put('whatsapp', log.Send_via_WhatsApp__c == true);
            m.put('sms', log.Send_via_SMS__c == true);
            m.put('createdDate', log.CreatedDate);
            m.put('modifiedDate', log.LastModifiedDate);
            result.add(m);
        }
        return result;
    }

    @AuraEnabled
    public static void savePhoneApproval(String recordId, Boolean approved) {
        try {
            String objectType = Id.valueOf(recordId)
                .getSObjectType()
                .getDescribe()
                .getName();
            if (objectType == 'Contact') {
                Contact c = new Contact(
                    Id = recordId,
                    Client_Approved_POA_by_Phone__c = approved
                );
                update c;
            } else {
                Finance_Consult__c f = new Finance_Consult__c(
                    Id = recordId,
                    Client_Approved_POA_by_Phone__c = approved
                );
                update f;
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}