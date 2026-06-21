public with sharing class MislakaController {
    @AuraEnabled
    public static void sendDataToMislaka(String recordId) {
        try {
            List<Finance_Consult__c> financeConsults = [
                SELECT Id, Mislaka_Data_Status__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
                WITH USER_MODE
            ];

            List<Contact> contacts = [
                SELECT Id, Mislaka_Data_Status__c
                FROM Contact
                WHERE Id = :recordId
                WITH USER_MODE
            ];

            if (financeConsults.size() > 0) {
                Finance_Consult__c financeConsult = financeConsults[0];
                Id userId = UserInfo.getUserId();

                financeConsult.Mislaka_Data_Status__c = 'Pending';
                update as user financeConsult;

                System.enqueueJob(
                    new EventXMLCreator(
                        recordId,
                        userId,
                        '9100',
                        new List<String>()
                    )
                );
            }

            if (contacts.size() > 0) {
                Contact contact = contacts[0];
                Id userId = UserInfo.getUserId();

                contact.Mislaka_Data_Status__c = 'Pending';
                update as user contact;

                System.enqueueJob(
                    new EventXMLCreator(
                        recordId,
                        userId,
                        '9100',
                        new List<String>()
                    )
                );
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static Boolean hasPendingMislakaRequest(String recordId) {
        // Single source of truth: the log table (Load_Identifier__c). The status
        // fields on Contact/Finance_Consult can get stuck as "Pending" when a
        // prior request never received a completion event, so we deliberately do
        // NOT consult them here.
        Id mislakaRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
            .get('Mislaka')
            .getRecordTypeId();
        List<Load_Identifier__c> pending = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE
                RecordTypeId = :mislakaRtId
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
        Boolean contactPWA = false;
        Boolean financePWA = false;
        try {
            List<Request_Log__c> contactRequestLog = [
                SELECT ID
                FROM Request_Log__c
                WHERE
                    Insured_Person__c = :recordId
                    AND Power_Of_Attorney_Type__c = '3'
                    AND Signing_Document_Status__c = 'Signed'
            ];

            List<Request_Log__c> financeRequestLog = [
                SELECT ID
                FROM Request_Log__c
                WHERE
                    Potential_Policy__c = :recordId
                    AND Power_Of_Attorney_Type__c = '3'
                    AND Signing_Document_Status__c = 'Signed'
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
                    result.put('isContact', true);
                    contactPWA = true;
                }
            }

            if (finances.size() > 0) {
                Finance_Consult__c finance = finances[0];
                if (finance.Client_Approved_POA_by_Phone__c == true) {
                    result.put('isContact', false);
                    financePWA = true;
                }
            }

            if (contactRequestLog.size() > 0) {
                contactPWA = true;
                result.put('isContact', true);
            }

            if (financeRequestLog.size() > 0) {
                financePWA = true;
                result.put('isContact', false);
            }

            // Populate the result map
            result.put('contactPWA', contactPWA);
            result.put('financePWA', financePWA);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
        System.Debug('mislaka result: ' + result);
        return result;
    }

    private class CustomException extends Exception {
    }

    @AuraEnabled
    public static void send2100Event(List<String> vatNumbers) {
        try {
            if (vatNumbers == null || vatNumbers.isEmpty()) {
                throw new CustomException('יש לבחור לפחות חברת ביטוח אחת');
            }
            Id userId = UserInfo.getUserId();
            System.enqueueJob(
                new EventXMLCreator('', userId, '2100', vatNumbers)
            );
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @InvocableMethod(
        label='Send 2100 request'
        description='processes 2100 request.'
    )
    public static void processRecords(List<InputWrapper> inputCollection) {
        List<String> vatNumbers = new List<String>(); // Collect VAT numbers
        Id userId = UserInfo.getUserId();

        for (InputWrapper input : inputCollection) {
            if (input.recordCollection != null) {
                for (Account record : input.recordCollection) {
                    if (record.ProFin__Vat_Number__c != null) {
                        vatNumbers.add(record.ProFin__Vat_Number__c);
                    }
                }
            }
        }

        System.enqueueJob(new EventXMLCreator('', userId, '2100', vatNumbers));
    }

    // Wrapper class to handle both input types
    public class InputWrapper {
        @InvocableVariable(
            label='Record Collection'
            description='The collection of records to process.'
        )
        public List<Account> recordCollection;
    }

    @AuraEnabled(cacheable=true)
    public static List<Account> getAllCarriers() {
        Id carrierRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        // The 2100 global request may only be sent to institutions on
        // the official MISLAKA mosdi list. We still surface plain
        // Account records (no architecture change) — just constrained
        // to those whose VAT appears in the Mislaka_Mosdi_Vat_List
        // static resource. Refresh that resource when MISLAKA
        // publishes an updated list.
        Set<String> allowedVats = getMosdiAllowedVats();
        if (allowedVats.isEmpty()) {
            // Failing closed (empty list) is the safer default — the
            // user sees nothing rather than sending 2100 to an
            // institution that isn't on the official list.
            return new List<Account>();
        }

        return [
            SELECT Id, Name, ProFin__Vat_Number__c
            FROM Account
            WHERE
                RecordTypeId = :carrierRecordTypeId
                AND ProFin__Vat_Number__c != NULL
                AND ProFin__Vat_Number__c IN :allowedVats
            ORDER BY Name ASC
        ];
    }

    /**
     * Reads the Mislaka_Mosdi_Vat_List static resource (JSON) and
     * returns the set of allowed carrier VAT numbers. Returns an empty
     * set if the resource is missing or malformed.
     */
    private static Set<String> getMosdiAllowedVats() {
        Set<String> vats = new Set<String>();
        try {
            List<StaticResource> resources = [
                SELECT Body
                FROM StaticResource
                WHERE Name = 'Mislaka_Mosdi_Vat_List'
                LIMIT 1
            ];
            if (resources.isEmpty()) {
                return vats;
            }
            String jsonBody = resources[0].Body.toString();
            Map<String, Object> parsed = (Map<String, Object>) JSON.deserializeUntyped(
                jsonBody
            );
            Object rawList = parsed.get('vatNumbers');
            if (rawList instanceof List<Object>) {
                for (Object v : (List<Object>) rawList) {
                    if (v != null) {
                        String s = String.valueOf(v).trim();
                        if (String.isNotBlank(s)) {
                            vats.add(s);
                        }
                    }
                }
            }
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'getMosdiAllowedVats failed: ' + e.getMessage()
            );
        }
        return vats;
    }
}