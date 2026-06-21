public with sharing class AccountService implements IAccountService {
    private IDML dml { get; private set; }

    public AccountService() {
        this(DMLFactory.getInstance());
    }

    public AccountService(DMLFactory dmlFactory) {
        this.dml = dmlFactory.dml;
        Database.DMLOptions options = new Database.DMLOptions();
        options.OptAllOrNone = true;
        this.dml.setOptions(options, System.AccessLevel.USER_MODE);
    }

    public List<Account> getAccounts(String mainAccountId) {
        return SelectorFactory.getInstance()
            .getAccountSelector(Account.getSObjectType())
            .selectAllAndExcludeId(
                new Set<Id>{ mainAccountId },
                new List<Schema.SObjectField>{ Account.Id, Account.Name }
            );
    }

    public List<Account> searchAccounts(
        String searchTerm,
        String mainAccountId
    ) {
        return SelectorFactory.getInstance()
            .getAccountSelector(Account.getSObjectType())
            .searchAccountAndExcludeId(
                new Set<Id>{ mainAccountId },
                new List<Schema.SObjectField>{ Account.Id, Account.Name },
                searchTerm
            );
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    public void mergeAccount(String mainAccountId, String accountToBeMergedId) {
        List<Contact> relatedContacts = SelectorFactory.getInstance()
            .getContactSelector(Contact.getSObjectType())
            .selectByAccountId(
                new Set<Id>{ accountToBeMergedId },
                new List<Schema.SObjectField>{
                    Contact.Id,
                    Contact.Household__c
                }
            );

        for (Contact contact : relatedContacts) {
            contact.Household__c = mainAccountId;
        }

        if (relatedContacts.size() > 0) {
            this.dml.doUpdate((List<SObject>) relatedContacts);
        }

        List<Finance_Consult__c> financeConsults = SelectorFactory.getInstance()
            .getFinanceConsultSelector(Finance_Consult__c.getSObjectType())
            .selectByAccountId(
                new Set<Id>{ accountToBeMergedId },
                new List<Schema.SObjectField>{
                    Finance_Consult__c.Id,
                    Finance_Consult__c.Client__c
                }
            );

        for (Finance_Consult__c financeConsult : financeConsults) {
            financeConsult.Client__c = mainAccountId;
        }

        if (financeConsults.size() > 0) {
            this.dml.doUpdate((List<SObject>) financeConsults);
        }

        List<Elementary_Policy__c> elementaryPolicies = SelectorFactory.getInstance()
            .getElementaryPolicySelector(Elementary_Policy__c.getSObjectType())
            .selectByAccountId(
                new Set<Id>{ accountToBeMergedId },
                new List<Schema.SObjectField>{
                    Elementary_Policy__c.Id,
                    Elementary_Policy__c.Household__c
                }
            );

        for (Elementary_Policy__c elementaryPolicy : elementaryPolicies) {
            elementaryPolicy.Household__c = mainAccountId;
        }

        if (elementaryPolicies.size() > 0) {
            this.dml.doUpdate((List<SObject>) elementaryPolicies);
        }

        List<Life_Policy__c> lifePolicies = SelectorFactory.getInstance()
            .getLifePolicySelector(Life_Policy__c.getSObjectType())
            .selectByAccountId(
                new Set<Id>{ accountToBeMergedId },
                new List<Schema.SObjectField>{
                    Life_Policy__c.Id,
                    Life_Policy__c.Household__c
                }
            );

        for (Life_Policy__c lifePolicy : lifePolicies) {
            lifePolicy.Household__c = mainAccountId;
        }

        if (lifePolicies.size() > 0) {
            this.dml.doUpdate((List<SObject>) lifePolicies);
        }

        List<Product__c> products = SelectorFactory.getInstance()
            .getProductSelector(Product__c.getSObjectType())
            .selectByAccountId(
                new Set<Id>{ accountToBeMergedId },
                new List<Schema.SObjectField>{
                    Life_Policy__c.Id,
                    Life_Policy__c.Carrier__c
                }
            );

        for (Product__c product : products) {
            product.Carrier__c = mainAccountId;
        }

        if (products.size() > 0) {
            this.dml.doUpdate((List<SObject>) products);
        }

        List<Life_Application__c> lifeApplications = SelectorFactory.getInstance()
            .getLifeApplicationSelector(Life_Application__c.getSObjectType())
            .selectByAccountId(
                new Set<Id>{ accountToBeMergedId },
                new List<Schema.SObjectField>{
                    Life_Policy__c.Id,
                    Life_Policy__c.Account__c
                }
            );

        for (Life_Application__c lifeApplication : lifeApplications) {
            lifeApplication.Account__c = mainAccountId;
        }

        if (lifeApplications.size() > 0) {
            this.dml.doUpdate((List<SObject>) lifeApplications);
        }

        List<ContentDocumentLink> cdls = SelectorFactory.getInstance()
            .getContentDocumentLinkSelector(
                ContentDocumentLink.getSObjectType()
            )
            .selectByLinkedEntityId(
                new Set<Id>{ accountToBeMergedId },
                new List<Schema.SObjectField>{
                    ContentDocumentLink.Id,
                    ContentDocumentLink.LinkedEntityId,
                    ContentDocumentLink.ContentDocumentId,
                    ContentDocumentLink.Visibility,
                    ContentDocumentLink.ShareType
                }
            );

        List<ContentDocumentLink> cdlsForMainAccount = SelectorFactory.getInstance()
            .getContentDocumentLinkSelector(
                ContentDocumentLink.getSObjectType()
            )
            .selectByLinkedEntityId(
                new Set<Id>{ mainAccountId },
                new List<Schema.SObjectField>{
                    ContentDocumentLink.Id,
                    ContentDocumentLink.LinkedEntityId,
                    ContentDocumentLink.ContentDocumentId,
                    ContentDocumentLink.Visibility,
                    ContentDocumentLink.ShareType
                }
            );

        Set<Id> mainAccountContentDocumentIds = new Set<Id>();
        for (ContentDocumentLink cdl : cdlsForMainAccount) {
            mainAccountContentDocumentIds.add(cdl.ContentDocumentId);
        }

        List<ContentDocumentLink> newCdlsToUpdate = new List<ContentDocumentLink>();
        for (ContentDocumentLink cdl : cdls) {
            if (
                !mainAccountContentDocumentIds.contains(cdl.ContentDocumentId)
            ) {
                ContentDocumentLink newCdl = new ContentDocumentLink();
                newCdl.LinkedEntityId = mainAccountId;
                newCdl.ContentDocumentId = cdl.ContentDocumentId;
                newCdl.Visibility = cdl.Visibility;
                newCdl.ShareType = cdl.ShareType;
                newCdlsToUpdate.add(newCdl);
            }
        }

        if (newCdlsToUpdate.size() > 0) {
            this.dml.doInsert((List<SObject>) newCdlsToUpdate);
        }

        this.dml.doDelete((SObject) new Account(Id = accountToBeMergedId));
    }
}