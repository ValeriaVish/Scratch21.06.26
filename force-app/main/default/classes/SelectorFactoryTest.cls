@isTest
class SelectorFactoryTest {
    @isTest
    static void testGetContactSelector() {
        IContactSelector contactSelector = SelectorFactory.getInstance()
            .getContactSelector(Contact.getSObjectType());

        Assert.isNotNull(
            contactSelector,
            'contactSelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            contactSelector instanceof MockContactSelector,
            'Since this is running in test context, an instance of MockContactSelector must be returned'
        );
    }

    @isTest
    static void testGetFinanceConsultSelector() {
        IFinanceConsultSelector financeConsultSelector = SelectorFactory.getInstance()
            .getFinanceConsultSelector(Finance_Consult__c.getSObjectType());

        Assert.isNotNull(
            financeConsultSelector,
            'financeConsultSelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            financeConsultSelector instanceof MockFinanceConsultSelector,
            'Since this is running in test context, an instance of MockFinanceConsultSelector must be returned'
        );
    }

    @isTest
    static void testGetAccountSelector() {
        IAccountSelector accountSelector = SelectorFactory.getInstance()
            .getAccountSelector(Account.getSObjectType());

        Assert.isNotNull(
            accountSelector,
            'accountSelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            accountSelector instanceof MockAccountSelector,
            'Since this is running in test context, an instance of MockAccountSelector must be returned'
        );
    }

    @isTest
    static void testGetContentDocumentLinkSelector() {
        IContentDocumentLinkSelector contentDocumentLinkSelector = SelectorFactory.getInstance()
            .getContentDocumentLinkSelector(
                ContentDocumentLink.getSObjectType()
            );

        Assert.isNotNull(
            contentDocumentLinkSelector,
            'contentDocumentLinkSelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            contentDocumentLinkSelector instanceof MockContentDocumentLinkSelector,
            'Since this is running in test context, an instance of MockContentDocumentLinkSelector must be returned'
        );
    }

    @isTest
    static void testGetElementaryPolicySelector() {
        IElementaryPolicySelector elementaryPolicySelector = SelectorFactory.getInstance()
            .getElementaryPolicySelector(Elementary_Policy__c.getSObjectType());

        Assert.isNotNull(
            elementaryPolicySelector,
            'elementaryPolicySelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            elementaryPolicySelector instanceof MockElementaryPolicySelector,
            'Since this is running in test context, an instance of MockElementaryPolicySelector must be returned'
        );
    }

    @isTest
    static void testGetLifePolicySelector() {
        ILifePolicySelector lifePolicySelector = SelectorFactory.getInstance()
            .getLifePolicySelector(Life_Policy__c.getSObjectType());

        Assert.isNotNull(
            lifePolicySelector,
            'lifePolicySelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            lifePolicySelector instanceof MockLifePolicySelector,
            'Since this is running in test context, an instance of MockLifePolicySelector must be returned'
        );
    }

    @isTest
    static void testGetProductSelector() {
        IProductSelector productSelector = SelectorFactory.getInstance()
            .getProductSelector(Product__c.getSObjectType());

        Assert.isNotNull(
            productSelector,
            'productSelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            productSelector instanceof MockProductSelector,
            'Since this is running in test context, an instance of MockProductSelector must be returned'
        );
    }

    @isTest
    static void testGetMortgageConsultSelector() {
        IMortgageConsultSelector selector = SelectorFactory.getInstance()
            .getMortgageConsultSelector();

        Assert.isNotNull(
            selector,
            'MortgageConsultSelector should not be null'
        );
        Assert.isTrue(
            selector instanceof MockMortgageConsultSelector,
            'Should return a MockMortgageConsultSelector in test context'
        );
    }

    @isTest
    static void testGetMortgageBankAccountSelector() {
        IMortgageBankAccountSelector selector = SelectorFactory.getInstance()
            .getMortgageBankAccountSelector();

        Assert.isNotNull(
            selector,
            'MortgageBankAccountSelector should not be null'
        );
        Assert.isTrue(
            selector instanceof MockMortgageBankAccountSelector,
            'Should return a MockMortgageBankAccountSelector in test context'
        );
    }

    @isTest
    static void testGetMortgageEmploymentSelector() {
        IMortgageEmploymentSelector selector = SelectorFactory.getInstance()
            .getMortgageEmploymentSelector();

        Assert.isNotNull(
            selector,
            'MortgageEmploymentSelector should not be null'
        );
        Assert.isTrue(
            selector instanceof MockMortgageEmploymentSelector,
            'Should return a MockMortgageEmploymentSelector in test context'
        );
    }

    @isTest
    static void testGetMortgageBorrowerSelector() {
        IMortgageBorrowerSelector selector = SelectorFactory.getInstance()
            .getMortgageBorrowerSelector();

        Assert.isNotNull(
            selector,
            'MortgageBorrowerSelector should not be null'
        );
        Assert.isTrue(
            selector instanceof MockMortgageBorrowerSelector,
            'Should return a MockMortgageBorrowerSelector in test context'
        );
    }

    @isTest
    static void testGetMortgageObligationSelector() {
        IMortgageObligationSelector selector = SelectorFactory.getInstance()
            .getMortgageObligationSelector();

        Assert.isNotNull(
            selector,
            'MortgageObligationSelector should not be null'
        );
        Assert.isTrue(
            selector instanceof MockMortgageObligationSelector,
            'Should return a MockMortgageObligationSelector in test context'
        );
    }

    @isTest
    static void testGetContactSelector_withUnknownType() {
        IContactSelector selector = SelectorFactory.getInstance()
            .getContactSelector(Account.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-Contact SObjectType'
        );
    }

    @isTest
    static void testGetFinanceConsultSelector_withUnknownType() {
        IFinanceConsultSelector selector = SelectorFactory.getInstance()
            .getFinanceConsultSelector(Contact.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-FinanceConsult SObjectType'
        );
    }

    @isTest
    static void testGetAccountSelector_withUnknownType() {
        IAccountSelector selector = SelectorFactory.getInstance()
            .getAccountSelector(Contact.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-Account SObjectType'
        );
    }

    @isTest
    static void testGetContentDocumentLinkSelector_withUnknownType() {
        IContentDocumentLinkSelector selector = SelectorFactory.getInstance()
            .getContentDocumentLinkSelector(Contact.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-ContentDocumentLink SObjectType'
        );
    }

    @isTest
    static void testGetElementaryPolicySelector_withUnknownType() {
        IElementaryPolicySelector selector = SelectorFactory.getInstance()
            .getElementaryPolicySelector(Contact.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-ElementaryPolicy SObjectType'
        );
    }

    @isTest
    static void testGetLifePolicySelector_withUnknownType() {
        ILifePolicySelector selector = SelectorFactory.getInstance()
            .getLifePolicySelector(Contact.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-LifePolicy SObjectType'
        );
    }

    @isTest
    static void testGetProductSelector_withUnknownType() {
        IProductSelector selector = SelectorFactory.getInstance()
            .getProductSelector(Contact.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-Product SObjectType'
        );
    }

    @isTest
    static void testGetLifeApplicationSelector_withUnknownType() {
        ILifeApplicationSelector selector = SelectorFactory.getInstance()
            .getLifeApplicationSelector(Contact.getSObjectType());
        Assert.isNull(
            selector,
            'Should return null for non-LifeApplication SObjectType'
        );
    }

    @isTest
    static void testGetLifeApplicationSelector() {
        ILifeApplicationSelector lifeApplicationSelector = SelectorFactory.getInstance()
            .getLifeApplicationSelector(Life_Application__c.getSObjectType());

        Assert.isNotNull(
            lifeApplicationSelector,
            'lifeApplicationSelector should not be null since it is instantiated by the SelectorFactory class'
        );

        Assert.isTrue(
            lifeApplicationSelector instanceof MockLifeApplicationSelector,
            'Since this is running in test context, an instance of MockLifeApplicationSelector must be returned'
        );
    }
}