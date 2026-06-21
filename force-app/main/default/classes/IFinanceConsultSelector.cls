public interface IFinanceConsultSelector {
    List<Finance_Consult__c> selectById(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );

    List<Finance_Consult__c> selectByAccountId(
        Set<id> idSet,
        List<Schema.SObjectField> fieldsToSelect
    );
}