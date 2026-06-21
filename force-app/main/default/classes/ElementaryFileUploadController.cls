public with sharing class ElementaryFileUploadController {
    @AuraEnabled
    public static void uploadFile(
        List<String> contentDocumentIds,
        String selectedCarrierVAT,
        String selectedCarrierName,
        String selectedOwnerId,
        String selectedProfitCenterId,
        String selectedSellRepId
    ) {
        String currentUserId = UserInfo.getUserId();

        List<FileUploadHandlerProdukzia.Request> requests = new List<FileUploadHandlerProdukzia.Request>();
        FileUploadHandlerProdukzia.Request req = new FileUploadHandlerProdukzia.Request();
        req.contentDocumentIDs = contentDocumentIds;
        req.linkedEntityId = currentUserId;
        req.filesType = 'Produkzia-Elementary';
        req.selectedCarrierVAT = selectedCarrierVAT;
        req.selectedCarrierName = selectedCarrierName;
        req.selectedOwnerId = selectedOwnerId;
        req.selectedProfitCenterId = selectedProfitCenterId;
        req.selectedSellRepId = selectedSellRepId;
        requests.add(req);

        FileUploadHandlerProdukzia.sendFileToApi(requests);
    }
}