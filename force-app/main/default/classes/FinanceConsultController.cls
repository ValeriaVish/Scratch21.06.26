public with sharing class FinanceConsultController {
    @suppresswarnings('pmd.CognitiveComplexity')
    @AuraEnabled(cacheable=true)
    public static List<FinanceConsultWrapper> getRelatedFinanceConsults(
        String parentId
    ) {
        try {
            Map<Id, String> financeConsultMap = new Map<Id, String>();
            List<Family_Member__c> familyMembers = new FamilyMemberService()
                .getFamilyMembersOfLead(parentId);
            for (Family_Member__c familyMember : familyMembers) {
                if (familyMember.Family_Member__c != parentId) {
                    if (
                        !financeConsultMap.containsKey(
                            familyMember.Family_Member__c
                        )
                    ) {
                        financeConsultMap.put(
                            familyMember.Family_Member__c,
                            familyMember.Relation_Type__c
                        );
                    }
                }
                if (familyMember.Lead__c != parentId) {
                    if (!financeConsultMap.containsKey(familyMember.Lead__c)) {
                        financeConsultMap.put(
                            familyMember.Lead__c,
                            familyMember.Relation_Type__c
                        );
                    }
                }
            }
            List<Finance_Consult__c> relatedFinanceConsults = new FinanceConsultService()
                .getRelatedFinanceConsults(financeConsultMap.keySet());
            List<FinanceConsultWrapper> financeConsultWrapperList = new List<FinanceConsultWrapper>();
            for (Finance_Consult__c financeConsult : relatedFinanceConsults) {
                String relationType = financeConsultMap.get(financeConsult.Id);
                financeConsultWrapperList.add(
                    new FinanceConsultWrapper(financeConsult, relationType)
                );
            }
            return financeConsultWrapperList;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    public class FinanceConsultWrapper {
        @AuraEnabled
        public Finance_Consult__c financeConsult;
        @AuraEnabled
        public String relationType;

        public FinanceConsultWrapper(
            Finance_Consult__c financeConsult,
            String relationType
        ) {
            this.financeConsult = financeConsult;
            this.relationType = relationType;
        }
    }
}