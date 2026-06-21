public with sharing class CreateLeadLwcController {
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getProfitCenters() {
        List<Map<String, String>> result = new List<Map<String, String>>();
        Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        List<Account> accounts = [
            SELECT Id, Name
            FROM Account
            WHERE RecordTypeId = :agencyRtId
            ORDER BY Name
            LIMIT 200
        ];
        for (Account a : accounts) {
            Map<String, String> m = new Map<String, String>();
            m.put('value', a.Id);
            m.put('label', a.Name);
            result.add(m);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getOfferRecordTypes() {
        List<Map<String, String>> result = new List<Map<String, String>>();
        List<RecordType> rts = [
            SELECT Id, toLabel(Name), toLabel(Description)
            FROM RecordType
            WHERE
                SobjectType = 'ProFin__Offer__c'
                AND DeveloperName != 'Bafi'
                AND IsActive = TRUE
            WITH SYSTEM_MODE
        ];
        for (RecordType rt : rts) {
            Map<String, String> m = new Map<String, String>();
            m.put('id', rt.Id);
            m.put('name', rt.Name);
            m.put('description', rt.Description != null ? rt.Description : '');
            result.add(m);
        }
        return result;
    }

    @AuraEnabled
    public static List<Map<String, String>> checkDuplicates(String phone) {
        if (String.isBlank(phone))
            return new List<Map<String, String>>();

        Id generalRtId = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
            .get('General')
            .getRecordTypeId();

        List<Finance_Consult__c> dupes = [
            SELECT
                Id,
                Name,
                Mobile_Phone__c,
                Email__c,
                National_ID_VAT_Number__c
            FROM Finance_Consult__c
            WHERE
                (Phone__c = :phone
                OR Mobile_Phone__c = :phone)
                AND RecordTypeId = :generalRtId
                AND Phone__c != NULL
            LIMIT 10
        ];

        List<Map<String, String>> result = new List<Map<String, String>>();
        for (Finance_Consult__c fc : dupes) {
            Map<String, String> m = new Map<String, String>();
            m.put('id', fc.Id);
            m.put('name', fc.Name);
            m.put('phone', fc.Mobile_Phone__c);
            m.put('email', fc.Email__c);
            m.put('nationalId', fc.National_ID_VAT_Number__c);
            result.add(m);
        }
        return result;
    }

    @AuraEnabled
    public static Map<String, Object> createLead(
        String firstName,
        String lastName,
        String phone,
        String email,
        String nationalId,
        Date birthDate,
        Date issueDate,
        String profitCenterId,
        List<String> offerRecordTypeIds
    ) {
        Map<String, Object> result = new Map<String, Object>();
        Savepoint sp = Database.setSavepoint();

        try {
            Id generalRtId = Schema.SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
                .get('General')
                .getRecordTypeId();

            Finance_Consult__c fc = new Finance_Consult__c();
            fc.Name = firstName + ' ' + lastName;
            fc.First_Name__c = firstName;
            fc.Last_Name__c = lastName;
            fc.Mobile_Phone__c = phone;
            fc.Email__c = email;
            fc.National_ID_VAT_Number__c = nationalId;
            fc.Birth_Date__c = birthDate;
            fc.Issue_Date__c = issueDate;
            fc.Profit_Center__c = profitCenterId;
            fc.Status__c = 'New';
            fc.RecordTypeId = generalRtId;
            insert fc;

            if (offerRecordTypeIds != null && !offerRecordTypeIds.isEmpty()) {
                createOffers(
                    fc.Id,
                    null,
                    null,
                    firstName,
                    lastName,
                    phone,
                    email,
                    profitCenterId,
                    offerRecordTypeIds
                );
            }

            result.put('success', true);
            result.put('recordId', fc.Id);
        } catch (Exception e) {
            Database.rollback(sp);
            result.put('success', false);
            result.put('error', e.getMessage());
        }
        return result;
    }

    @AuraEnabled
    public static Map<String, Object> createOffersForExisting(
        String financeConsultId,
        String firstName,
        String lastName,
        String phone,
        String email,
        List<String> offerRecordTypeIds
    ) {
        Map<String, Object> result = new Map<String, Object>();
        try {
            Finance_Consult__c fc = [
                SELECT Id, Insured_Person__c, Client__c, Profit_Center__c
                FROM Finance_Consult__c
                WHERE Id = :financeConsultId
                LIMIT 1
            ];
            createOffers(
                fc.Id,
                fc.Insured_Person__c,
                fc.Client__c,
                firstName,
                lastName,
                phone,
                email,
                fc.Profit_Center__c,
                offerRecordTypeIds
            );
            result.put('success', true);
            result.put('recordId', fc.Id);
        } catch (Exception e) {
            result.put('success', false);
            result.put('error', e.getMessage());
        }
        return result;
    }

    private static void createOffers(
        Id leadId,
        Id insuredPersonId,
        Id clientId,
        String firstName,
        String lastName,
        String phone,
        String email,
        String profitCenterId,
        List<String> offerRecordTypeIds
    ) {
        Map<Id, RecordType> rtMap = new Map<Id, RecordType>(
            [SELECT Id, Name FROM RecordType WHERE Id IN :offerRecordTypeIds]
        );

        List<Offer__c> offers = new List<Offer__c>();
        for (String rtId : offerRecordTypeIds) {
            RecordType rt = rtMap.get(rtId);
            String offerName =
                (rt != null ? rt.Name : '') +
                ' - ' +
                firstName +
                ' ' +
                lastName;

            Offer__c o = new Offer__c();
            o.Name = offerName.length() > 80
                ? offerName.substring(0, 80)
                : offerName;
            o.Lead__c = leadId;
            o.RecordTypeId = rtId;
            o.Status__c = 'New';
            o.Sales_Representative__c = UserInfo.getUserId();
            if (insuredPersonId != null)
                o.Insured_Person__c = insuredPersonId;
            if (clientId != null)
                o.Client__c = clientId;
            if (String.isNotBlank(profitCenterId))
                o.Profit_Center__c = profitCenterId;
            offers.add(o);
        }
        if (!offers.isEmpty()) {
            insert offers;
        }
    }
}