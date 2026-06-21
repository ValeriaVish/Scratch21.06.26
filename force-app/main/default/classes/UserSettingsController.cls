public with sharing class UserSettingsController {
    @AuraEnabled(cacheable=true)
    public static User getUserSettings() {
        return [
            SELECT
                Id,
                Name,
                Email,
                ProFin__Agency_Vat_Number__c,
                ProFin__Mislaka_City__c,
                ProFin__Mislaka_Street__c,
                ProFin__Mislaka_House_Number__c,
                ProFin__Mislaka_Phone__c,
                ProFin__Zip_Code__c,
                White_Label__c,
                ProFin__Mislaka_Authorized__c,
                ProFin__Har_Habituch_Authorized__c
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
    }

    @AuraEnabled
    public static Map<String, Object> saveUserSettings(
        String agencyVat,
        String city,
        String street,
        String houseNumber,
        String phone,
        String zipCode
    ) {
        User u = new User(Id = UserInfo.getUserId());
        u.ProFin__Agency_Vat_Number__c = agencyVat;
        u.ProFin__Mislaka_City__c = city;
        u.ProFin__Mislaka_Street__c = street;
        u.ProFin__Mislaka_House_Number__c = houseNumber;
        u.ProFin__Mislaka_Phone__c = phone;
        u.ProFin__Zip_Code__c = zipCode;
        update u;

        Map<String, Object> result = new Map<String, Object>();
        result.put('success', true);

        // Validate profit center exists
        if (String.isNotBlank(agencyVat)) {
            Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Agency')
                .getRecordTypeId();
            List<Account> agencies = [
                SELECT Id, Name
                FROM Account
                WHERE RecordTypeId = :agencyRtId AND Vat_Number__c = :agencyVat
                LIMIT 1
            ];
            if (!agencies.isEmpty()) {
                result.put('profitCenterName', agencies[0].Name);
            } else {
                result.put(
                    'profitCenterWarning',
                    'לא נמצא מרכז רווח עם מספר ע.מ ' + agencyVat
                );
            }
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getProfitCenterStatus() {
        User u = [
            SELECT ProFin__Agency_Vat_Number__c
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
        Map<String, Object> result = new Map<String, Object>();

        if (String.isBlank(u.ProFin__Agency_Vat_Number__c)) {
            result.put('status', 'missing');
            result.put('message', 'לא הוגדר מספר ע.מ / ח.פ');
            return result;
        }

        Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        List<Account> agencies = [
            SELECT Id, Name
            FROM Account
            WHERE
                RecordTypeId = :agencyRtId
                AND Vat_Number__c = :u.ProFin__Agency_Vat_Number__c
            LIMIT 1
        ];

        if (!agencies.isEmpty()) {
            result.put('status', 'connected');
            result.put('name', agencies[0].Name);
            result.put('message', agencies[0].Name);
        } else {
            result.put('status', 'not_found');
            result.put(
                'message',
                'לא נמצא מרכז רווח עם מספר ע.מ ' +
                u.ProFin__Agency_Vat_Number__c
            );
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<Account> getAgencyAccounts() {
        Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        return [
            SELECT Id, Name, Vat_Number__c
            FROM Account
            WHERE RecordTypeId = :agencyRtId AND Vat_Number__c != NULL
            ORDER BY Name ASC
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static void linkProfitCenter(Id accountId) {
        Account agency = [
            SELECT Id, Vat_Number__c
            FROM Account
            WHERE Id = :accountId
            LIMIT 1
        ];
        String vat = agency.Vat_Number__c;
        if (String.isBlank(vat)) {
            throw new AuraHandledException('לחשבון שנבחר אין מספר ע.מ');
        }
        User u = new User(Id = UserInfo.getUserId());
        u.ProFin__Agency_Vat_Number__c = vat;
        update u;
    }

    @AuraEnabled
    public static ContentVersion getLicenseFile() {
        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :UserInfo.getUserId()
            ORDER BY ContentDocument.CreatedDate DESC
        ];

        if (links.isEmpty())
            return null;

        // Find the most recent file with "license" or "רישיון" in the title
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink link : links) {
            docIds.add(link.ContentDocumentId);
        }

        List<ContentVersion> versions = [
            SELECT Id, Title, CreatedDate, ContentDocumentId
            FROM ContentVersion
            WHERE ContentDocumentId IN :docIds AND IsLatest = TRUE
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];

        return versions.isEmpty() ? null : versions[0];
    }

    @AuraEnabled
    public static void deleteLicenseFile() {
        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :UserInfo.getUserId()
            ORDER BY ContentDocument.CreatedDate DESC
            LIMIT 1
        ];

        if (!links.isEmpty()) {
            delete new ContentDocument(Id = links[0].ContentDocumentId);
        }
    }
}