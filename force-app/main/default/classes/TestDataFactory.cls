@isTest
public with sharing class TestDataFactory {
    /**
     * Creates the Insurance Company account that requires System Administrator profile.
     * Must be called BEFORE createTestData(), outside any System.runAs(standardUser) block,
     * to satisfy the Restrict_Insurance_Companies_Creation validation rule.
     */
    public static Account createInsuranceCompany() {
        Id InsuranceCompaniesAccountRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        Account InsuranceCompany = new Account(
            Name = 'InsuranceCompany',
            RecordTypeId = InsuranceCompaniesAccountRecordTypeId,
            Carrier_Email__c = 'test@insurancecompany.com',
            Mobile_Phone__c = '0500000000',
            Vat_Number__c = '123456789'
        );
        insert InsuranceCompany;
        return InsuranceCompany;
    }

    public static void createTestData() {
        List<Account> existing = [
            SELECT Id
            FROM Account
            WHERE RecordType.DeveloperName = 'Insurance_Companies'
            LIMIT 1
        ];
        Account InsuranceCompany = existing.isEmpty()
            ? createInsuranceCompany()
            : existing[0];
        createTestDataWithInsuranceCompany(InsuranceCompany);
    }

    public static void createTestDataWithInsuranceCompany(
        Account InsuranceCompany
    ) {
        ContentDocumentLinkTriggerHandler.byPassTrigger = true;
        Id householdAccountRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        Id clientContactRecordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();

        Account account1 = new Account(
            Name = 'Account Test 1',
            RecordTypeId = householdAccountRecordTypeId
        );
        insert account1;

        Account account2 = new Account(
            Name = 'Account Test 2',
            RecordTypeId = householdAccountRecordTypeId
        );
        insert account2;

        Account account3 = new Account(
            Name = 'Account Test 3',
            RecordTypeId = householdAccountRecordTypeId
        );
        insert account3;

        Account account4 = new Account(
            Name = 'Account 4 (does not have the search term intended)',
            RecordTypeId = householdAccountRecordTypeId
        );
        insert account4;

        Contact contact1 = new Contact(
            LastName = 'Contact Test 1',
            Household__c = account1.Id,
            RecordTypeId = clientContactRecordTypeId
        );
        insert contact1;

        Contact contact2 = new Contact(
            LastName = 'Contact Test 2',
            Household__c = account2.Id,
            RecordTypeId = clientContactRecordTypeId
        );
        insert contact2;

        ContentVersion version1 = new ContentVersion(
            Title = 'File Name 1',
            PathOnClient = 'sample1.jpg',
            VersionData = EncodingUtil.base64Decode('sample data in a file'),
            Origin = 'H'
        );
        insert version1;

        version1 = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :version1.Id
        ];

        ContentDocumentLink cdl1 = new ContentDocumentLink();
        cdl1.LinkedEntityId = account1.Id;
        cdl1.ContentDocumentId = version1.ContentDocumentId;
        cdl1.Visibility = 'AllUsers';
        cdl1.ShareType = 'v';

        insert cdl1;

        ContentVersion version2 = new ContentVersion(
            Title = 'File Name 2',
            PathOnClient = 'sample2.jpg',
            VersionData = EncodingUtil.base64Decode('sample data in a file'),
            Origin = 'H'
        );
        insert version2;

        version2 = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :version2.Id
        ];

        ContentDocumentLink newCdl = new ContentDocumentLink();
        newCdl.LinkedEntityId = contact1.Id;
        newCdl.ContentDocumentId = version2.ContentDocumentId;
        newCdl.Visibility = 'AllUsers';
        newCdl.ShareType = 'V';

        insert newCdl;

        ContentDocumentLinkTriggerHandler.byPassTrigger = false;

        Finance_Consult__c financeConsult = new Finance_Consult__c();
        financeConsult.First_Name__c = 'Joe';
        financeConsult.Last_Name__c = 'Doe';
        financeConsult.Client__c = account1.Id;

        insert financeConsult;

        Elementary_Policy__c elementaryPolicy = new Elementary_Policy__c();
        elementaryPolicy.Name = 'Test';
        elementaryPolicy.Household__c = account1.Id;

        insert elementaryPolicy;

        Life_Policy__c lifePolicy = new Life_Policy__c();
        lifePolicy.Name = 'Test';
        lifePolicy.Household__c = account1.Id;

        insert lifePolicy;

        Product__c product = new Product__c();
        product.Name = 'Test';
        product.Carrier__c = account1.Id;

        insert product;

        Life_Application__c lifeApplication = new Life_Application__c();
        lifeApplication.Name = 'Test';
        lifeApplication.Account__c = account1.Id;
        lifeApplication.Insurance_Company__c = InsuranceCompany.id;
        lifeApplication.Operation_Action_Type__c = 'New';

        insert lifeApplication;
    }
}