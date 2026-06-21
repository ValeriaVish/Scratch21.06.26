/**
 * @deprecated  Replaced by InsuranceCompaniesController.linkLicenseFileToAgency.
 *              No callers remain in the package — the Upload_Agency_License_File
 *              Flow has been deactivated (status: Obsolete) and removed from all
 *              page layouts. Both entry points (the indicator-card modal in
 *              getInformationFromInsuranceCompanies and the new
 *              Account.Upload_Agent_License LWC Quick Action) now invoke the
 *              @AuraEnabled method directly. Class kept around as orphan dead
 *              metadata — the @Deprecated annotation is not used here because
 *              Salesforce only allows it on `global` declarations, and this class
 *              is `public`. Physical deletion is gated by the
 *              "Remove Metadata Components from 2GP" pilot enrollment.
 */
public with sharing class AgencyUpdater {
    @InvocableMethod(label='Update agency record')
    public static void sendFileToApi(List<Request> requests) {
        for (Request reqData : requests) {
            for (String contentDocumentId : reqData.contentDocumentIDs) {
                // Call the future method to handle the file upload asynchronously
                updateAccountWithFileId(reqData.accountId, contentDocumentId);
            }
        }
    }

    public static void updateAccountWithFileId(Id accountId, Id fileId) {
        // Fetch the Record Type ID for 'Agency' once and cache it for reuse
        Id agencyRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        System.Debug(agencyRecordTypeId);

        // Query the Account record.
        Account acc = [
            SELECT
                Id,
                ProFin__Has_Agent_License_File__c,
                ProFin__Agent_License_File_Id__c,
                RecordTypeId
            FROM Account
            WHERE Id = :accountId
            WITH USER_MODE
            LIMIT 1
        ];

        if (acc != null && acc.RecordTypeId == agencyRecordTypeId) {
            // Update fields: File_Uploaded__c (checkbox) and File_ID__c (text field)
            acc.ProFin__Has_Agent_License_File__c = true; // Assuming the checkbox should be set to true when a file is uploaded
            acc.ProFin__Agent_License_File_Id__c = fileId;
            // Perform the update
            update as user acc;

            // Attach the file to the Account (if not already attached)
            ContentDocumentLink link = new ContentDocumentLink();
            link.ContentDocumentId = fileId;
            link.LinkedEntityId = accountId;
            link.ShareType = 'V'; // View permission
            link.Visibility = 'AllUsers';

            try {
                insert link;
            } catch (DmlException e) {
                // Optional: handle duplicate link error gracefully
                System.debug('Failed to attach file: ' + e.getMessage());
            }
        }
    }

    public class Request {
        @InvocableVariable(label='Content Document IDs')
        public List<String> contentDocumentIDs;

        @InvocableVariable(label='Account ID')
        public String accountId;
    }
}