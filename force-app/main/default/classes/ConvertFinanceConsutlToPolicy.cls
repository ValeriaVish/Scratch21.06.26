public with sharing class ConvertFinanceConsutlToPolicy {
    @InvocableMethod(
        label='Convert Finance Consult To Policy'
        description='Converts Finance Consult into a policy'
    )
    public static void convertToPolicy(List<String> ids) {
        try {
            List<Finance_Consult__c> financeConsults = [
                SELECT Id
                FROM Finance_Consult__c
                WHERE Id IN :ids
                WITH USER_MODE
            ];
            if (financeConsults.size() > 0) {
                Elementary_Policy__c elementaryPolicy = new Elementary_Policy__c(
                    Name = 'Elementary Policy',
                    Lead__c = financeConsults[0].Id
                );

                insert as user elementaryPolicy;
            }
        } catch (Exception ex) {
            throw new CustomException(ex.getMessage());
        }
    }

    private class CustomException extends Exception {
    }
}