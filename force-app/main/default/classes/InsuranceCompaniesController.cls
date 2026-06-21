public with sharing class InsuranceCompaniesController {
    @AuraEnabled
    public static void sendDataToInsuranceCompanies(
        String recordId,
        String licenseDocumentId
    ) {
        try {
            NotificationPublisher pub = new NotificationPublisher(
                'Productive_B2B'
            );

            Id userId = UserInfo.getUserId();

            if (
                !PermissionSetService.currentUserHasPermissionSet(
                    'Insurance_Companies'
                )
            ) {
                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! למשתמש אין הרשאות מתאימות - ' +
                    userId,
                    userId,
                    null,
                    userId
                );
                throw new CustomException(
                    'You do not have permission for this button. Please Contact your admin or developer.'
                );
            }

            System.enqueueJob(
                new InsuranceCompaniesQueueable(recordId, licenseDocumentId)
            );
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description Wrapper returned by getAgencyDetails.
     *              Either 'account' is populated (success) or 'errorCode' explains why it is not:
     *              - NO_VAT    : the running user has no Agency_Vat_Number__c configured
     *              - NO_AGENCY : no Agency Account found with a matching Vat_Number__c
     */
    public class AgencyDetailsResult {
        @AuraEnabled
        public Account account;
        @AuraEnabled
        public String errorCode;
    }

    /**
     * @description Resolves the Agency Account for the running user.
     *              Used by LWCs on the Order Third Party Information tab to identify
     *              the agent's agency (e.g. for license file checks and flow input).
     * @return AgencyDetailsResult with the matched Account, or an errorCode if resolution fails
     */
    @AuraEnabled(cacheable=true)
    public static AgencyDetailsResult getAgencyDetails() {
        try {
            AgencyDetailsResult result = new AgencyDetailsResult();
            String userId = UserInfo.getUserId();
            List<User> users = [
                SELECT Id, Agency_Vat_Number__c
                FROM USER
                WHERE Id = :userId
                WITH SYSTEM_MODE
                LIMIT 1
            ];

            // User is not configured with a VAT number — cannot resolve agency
            if (users.isEmpty() || users[0].Agency_Vat_Number__c == null) {
                result.errorCode = 'NO_VAT';
                return result;
            }

            User user = users[0];
            String agencyVatNumber = user.Agency_Vat_Number__c;
            List<Account> accounts = [
                SELECT
                    Id,
                    Name,
                    Has_Agent_License_File__c,
                    Agent_License_File_Id__c
                FROM Account
                WHERE Vat_Number__c = :agencyVatNumber
                WITH USER_MODE
                LIMIT 1
            ];

            // No Agency Account found with a VAT number matching the user's
            if (accounts.isEmpty()) {
                result.errorCode = 'NO_AGENCY';
                return result;
            }

            result.account = accounts[0];
            return result;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description Links an uploaded license file to the running user's Agency Account
     *              and flips Has_Agent_License_File__c. Called from the indicator-card
     *              modal in getInformationFromInsuranceCompanies and from the
     *              Account.Upload_License_File LWC quick action.
     *              On a DML/validation failure, throws AuraHandledException with the
     *              parsed validation message so the LWC can show it in a toast.
     */
    @AuraEnabled
    public static void linkLicenseFileToAgency(
        Id accountId,
        Id contentDocumentId
    ) {
        try {
            Id agencyRecordTypeId = Schema.SObjectType.Account
                .getRecordTypeInfosByDeveloperName()
                .get('Agency')
                .getRecordTypeId();

            List<Account> accs = [
                SELECT Id, RecordTypeId
                FROM Account
                WHERE Id = :accountId
                WITH USER_MODE
                LIMIT 1
            ];
            // Match the legacy AgencyUpdater behaviour: silently no-op for non-Agency records
            if (accs.isEmpty() || accs[0].RecordTypeId != agencyRecordTypeId) {
                return;
            }

            Account acc = accs[0];
            acc.Has_Agent_License_File__c = true;
            acc.Agent_License_File_Id__c = contentDocumentId;
            update as user acc;
            // ContentDocumentLink is created by <lightning-file-upload record-id=...>
        } catch (DmlException e) {
            // Surface only the validation-rule message, not the full DML envelope
            throw new AuraHandledException(e.getDmlMessage(0));
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Boolean> checkPowerOfAttorney(String recordId) {
        Map<String, Boolean> result = new Map<String, Boolean>{
            'exist' => false,
            'signed' => false,
            // True when an Appendix-B POA is marked Signed but has NO signed PDF
            // attached (phone-approved, or an EasyDoc fetch that never delivered).
            // The carrier send REQUIRES the signed document, so this must NOT count
            // as signed for gating — surfaced separately so the UI can explain why.
            'signedNoFile' => false
        };

        // A POA is only usable here when it is Signed AND the signed PDF is attached
        // to the Request_Log (that is exactly what InsuranceCompaniesQueueable needs).
        List<Request_Log__c> poaLogs = [
            SELECT
                Id,
                Power_Of_Attorney_Type__c,
                Signing_Document_Status__c,
                (SELECT Id FROM ContentDocumentLinks LIMIT 1)
            FROM Request_Log__c
            WHERE
                (Insured_Person__c = :recordId
                OR Potential_Policy__c = :recordId)
                AND Power_Of_Attorney_Type__c = '2'
        ];

        for (Request_Log__c poa : poaLogs) {
            result.put('exist', true);
            Boolean isSigned = poa.Signing_Document_Status__c == 'Signed';
            Boolean hasFile = !poa.ContentDocumentLinks.isEmpty();
            if (isSigned && hasFile) {
                result.put('signed', true);
                result.put('signedNoFile', false);
                break;
            }
            if (isSigned && !hasFile) {
                result.put('signedNoFile', true);
            }
        }

        System.Debug('result: ' + result);
        return result;
    }

    /**
     * @description Checks if there is an active (non-Failed) insurance company request
     *              for the given contact or finance consult record
     * @param recordId The Contact or Finance_Consult__c record ID
     * @return Boolean True if an active request exists, false otherwise
     */
    @AuraEnabled(cacheable=true)
    public static Boolean hasActiveInsuranceRequest(String recordId) {
        try {
            RecordTypeInfo rtInfo = Schema.SObjectType.Load_Identifier__c
                .getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies');

            if (rtInfo == null) {
                return false;
            }

            Id insuranceCompaniesRecordTypeId = rtInfo.getRecordTypeId();

            List<Load_Identifier__c> activeRequests = [
                SELECT Id, Load_Status__c
                FROM Load_Identifier__c
                WHERE
                    (Insured_Person__c = :recordId
                    OR Potential__c = :recordId)
                    AND RecordTypeId = :insuranceCompaniesRecordTypeId
                    AND Load_Status__c != 'Failed'
                LIMIT 1
            ];

            return !activeRequests.isEmpty();
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description Checks if there is at least one Life or Elementary policy
     *              received from Har Habitoh for the given contact or finance consult record
     * @param recordId The Contact or Finance_Consult__c record ID
     * @return Boolean True if at least one matching policy exists, false otherwise
     */
    @AuraEnabled(cacheable=true)
    public static Boolean hasHarHabitohPolicies(String recordId) {
        try {
            List<Life_Policy__c> lifePolicies = [
                SELECT Id
                FROM Life_Policy__c
                WHERE
                    (Insured_Person__c = :recordId
                    OR Potential__c = :recordId)
                    AND Source__c = 'Har Habitoh'
                LIMIT 1
            ];

            if (!lifePolicies.isEmpty()) {
                return true;
            }

            List<Elementary_Policy__c> elementaryPolicies = [
                SELECT Id
                FROM Elementary_Policy__c
                WHERE
                    (Insured_Person__c = :recordId
                    OR Lead__c = :recordId)
                    AND Policy_Source__c = 'Har Habitoh'
                LIMIT 1
            ];

            return !elementaryPolicies.isEmpty();
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    private class CustomException extends Exception {
    }
}