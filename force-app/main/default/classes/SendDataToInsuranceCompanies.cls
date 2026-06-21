public with sharing class SendDataToInsuranceCompanies {
    @AuraEnabled
    public static void sendDataToInsuranceCompanies(String recordId) {
        try {
            List<Finance_Consult__c> financeConsults = [
                SELECT Id, Insurance_Companies_Data_Status__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
                WITH USER_MODE
            ];
            if (financeConsults.size() > 0) {
                Finance_Consult__c financeConsult = financeConsults[0];
                if (
                    PermissionSetService.currentUserHasPermissionSet(
                        'Insurance_Companies'
                    )
                ) {
                    financeConsult.Insurance_Companies_Data_Status__c = 'Pending';
                    update as user financeConsult;

                    /* System.enqueueJob(
                        new InsuranceCompaniesQueueable(recordId)
                    ); */
                } else {
                    throw new CustomException(
                        'You do not have permission for this button. Please Contact your admin or developer.'
                    );
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    private class CustomException extends Exception {
    }
}