public with sharing class LifeFileUploadController {
    // Harel and Hachshara split production exports across two files:
    // RP/SP (clients + policies) and RB/SB (covers only). Uploading
    // RB/SB on its own makes the Lambda parser bail out with "no
    // clients file". Match the LWC validation here so a custom client
    // (Workbench, Postman, etc.) hitting uploadFile directly gets the
    // same actionable error instead of an opaque "Waiting For Data"
    // forever.
    @TestVisible
    private static final Set<String> COVERS_ONLY_VATS = new Set<String>{
        '520004078', // הראל
        '520042177' // הכשרה
    };

    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getAgencies() {
        List<Map<String, String>> result = new List<Map<String, String>>();
        Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        for (Account a : [
            SELECT Id, Name
            FROM Account
            WHERE RecordTypeId = :agencyRtId
            ORDER BY Name
            LIMIT 200
        ]) {
            result.add(
                new Map<String, String>{ 'value' => a.Id, 'label' => a.Name }
            );
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getActiveUsers() {
        List<Map<String, String>> result = new List<Map<String, String>>();
        for (User u : [
            SELECT Id, Name
            FROM User
            WHERE IsActive = TRUE
            ORDER BY Name
            LIMIT 200
        ]) {
            result.add(
                new Map<String, String>{ 'value' => u.Id, 'label' => u.Name }
            );
        }
        return result;
    }

    @AuraEnabled
    public static void uploadFile(
        List<String> contentDocumentIds,
        String selectedCarrierVAT,
        String selectedCarrierName,
        String selectedOwnerId,
        String selectedProfitCenterId,
        String selectedSellRepId
    ) {
        validateNotCoversOnly(contentDocumentIds, selectedCarrierVAT);

        String currentUserId = UserInfo.getUserId();

        List<FileUploadHandlerProdukzia.Request> requests = new List<FileUploadHandlerProdukzia.Request>();
        FileUploadHandlerProdukzia.Request req = new FileUploadHandlerProdukzia.Request();
        req.contentDocumentIDs = contentDocumentIds;
        req.linkedEntityId = currentUserId;
        req.filesType = 'Produkzia-Life';
        req.selectedCarrierVAT = selectedCarrierVAT;
        req.selectedCarrierName = selectedCarrierName;
        req.selectedOwnerId = String.isNotBlank(selectedOwnerId)
            ? selectedOwnerId
            : null;
        req.selectedProfitCenterId = String.isNotBlank(selectedProfitCenterId)
            ? selectedProfitCenterId
            : null;
        req.selectedSellRepId = String.isNotBlank(selectedSellRepId)
            ? selectedSellRepId
            : null;
        requests.add(req);

        FileUploadHandlerProdukzia.sendFileToApi(requests);
    }

    @TestVisible
    private static void validateNotCoversOnly(
        List<String> contentDocumentIds,
        String selectedCarrierVAT
    ) {
        if (!COVERS_ONLY_VATS.contains(selectedCarrierVAT))
            return;
        if (contentDocumentIds == null || contentDocumentIds.isEmpty())
            return;

        for (ContentVersion cv : [
            SELECT Title
            FROM ContentVersion
            WHERE ContentDocumentId IN :contentDocumentIds AND IsLatest = TRUE
        ]) {
            String title = cv.Title == null ? '' : cv.Title.trim();
            String upper = title.toUpperCase();
            if (upper.startsWith('RB') || upper.startsWith('SB')) {
                throw new AuraHandledException(
                    'הקובץ ' +
                        title +
                        ' הוא RB/SB (כיסויים בלבד). יש לארוז אותו ' +
                        'יחד עם קובץ RP/SP מתאים בתוך ZIP אחד ולהעלות שוב.'
                );
            }
        }
    }
}