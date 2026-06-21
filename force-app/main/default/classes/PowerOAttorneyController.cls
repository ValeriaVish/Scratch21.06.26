public with sharing class PowerOAttorneyController {
    @AuraEnabled
    public static List<Request_Log__c> getPowerOfAttorneyDetails(
        String financeConsultId
    ) {
        try {
            Id signingDocumentsRecordTypeId = SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
                .get('Signing_Documents')
                .getRecordTypeId();
            return [
                SELECT
                    Id,
                    Signing_Document_Status__c,
                    toLabel(Power_Of_Attorney_Type__c),
                    Document_ID__c,
                    Carrier__r.Name,
                    Policy_Number__c
                FROM Request_Log__c
                WHERE
                    Potential_Policy__c = :financeConsultId
                    AND toLabel(
                        Power_Of_Attorney_Type__c
                    ) = 'Appendix B - Power of attorney from the insurance candidate'
                    AND RecordTypeId = :signingDocumentsRecordTypeId
                WITH USER_MODE
            ];
        } catch (Exception ex) {
            throw new AuraHandledException(ex.getMessage());
        }
    }
}