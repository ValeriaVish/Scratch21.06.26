public with sharing class ConvertToPolicy {
    @InvocableMethod(
        label='Convert Application To Policy'
        description='Converts application into a policy'
    )
    public static void convertApplicationToPolicy(List<String> ids) {
        List<Life_Application__c> applications = [
            SELECT
                Id,
                Insured_Person__c,
                Account__c,
                Insurance_Company__c,
                Lead__r.National_ID_VAT_Number__c,
                Lead__r.Last_Name__c
            FROM Life_Application__c
            WHERE Id IN :ids
            WITH USER_MODE
        ];

        Life_Application__c application = new Life_Application__c();

        if (applications.size() > 0) {
            application.Id = applications[0].Id;
            application.Insured_Person__c = applications[0].Insured_Person__c;
            application.Account__c = applications[0].Account__c;
            application.Insurance_Company__c = applications[0]
                .Insurance_Company__c;

            if (application.Insured_Person__c == null) {
                Contact contact = new Contact(
                    Id_Type__c = 'Id',
                    Employment_Status__c = 'independent',
                    LastName = applications[0].Lead__r.Last_Name__c,
                    National_ID__c = applications[0]
                        .Lead__r.National_ID_VAT_Number__c
                );
                insert as user contact;

                application.Insured_Person__c = contact.Id;
            }

            if (application.Account__c == null) {
                Account acc = new Account();
                acc.Name = 'household acc';
                insert as user acc;

                application.Account__c = acc.Id;
            }

            RecordType insuranceCompanyRecordType = [
                SELECT Id
                FROM RecordType
                WHERE
                    SObjectType = 'Account'
                    AND DeveloperName = 'Insurance_Companies'
                LIMIT 1
            ];

            if (application.Insurance_Company__c == null) {
                Account acc = new Account();
                acc.Name = 'Carrier acc';
                acc.RecordTypeId = insuranceCompanyRecordType.Id;
                insert as user acc;

                application.Insurance_Company__c = acc.Id;
            }
        }

        Id savingsPlanPolicyId = SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
            .get('Savings_Plan')
            .getRecordTypeId();

        Life_Policy__c policy = new Life_Policy__c();
        policy.Insured_Person__c = application.Insured_Person__c;
        policy.Account__c = application.Account__c;
        policy.Carrier__c = application.Insurance_Company__c;
        policy.Policy_Number__c = 'xxxx';
        policy.RecordTypeId = savingsPlanPolicyId;
        policy.Source__c = 'From Application';
        policy.Policy_Status__c = '1';
        insert as user policy;

        application.Policy__c = policy.Id;

        update as user application;
    }
}