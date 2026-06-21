public with sharing class SelectorFactory {
    private static SelectorFactory instance;

    public static SelectorFactory getInstance() {
        if (instance == null) {
            instance = new SelectorFactory();
        }
        return instance;
    }

    public IContactSelector getContactSelector(SObjectType sObjectType) {
        switch on String.valueOf(sObjectType) {
            when 'Contact' {
                if (!Test.isRunningTest()) {
                    return new ContactSelector();
                } else {
                    return new MockContactSelector();
                }
            }
        }
        return null;
    }
    public IFinanceConsultSelector getFinanceConsultSelector(
        SObjectType sObjectType
    ) {
        switch on String.valueOf(sObjectType) {
            when 'ProFin__Finance_Consult__c' {
                if (!Test.isRunningTest()) {
                    return new FinanceConsultSelector();
                } else {
                    return new MockFinanceConsultSelector();
                }
            }
        }
        return null;
    }

    public IAccountSelector getAccountSelector(SObjectType sObjectType) {
        switch on String.valueOf(sObjectType) {
            when 'Account' {
                if (!Test.isRunningTest()) {
                    return new AccountSelector();
                } else {
                    return new MockAccountSelector();
                }
            }
        }
        return null;
    }

    public IContentDocumentLinkSelector getContentDocumentLinkSelector(
        SObjectType sObjectType
    ) {
        switch on String.valueOf(sObjectType) {
            when 'ContentDocumentLink' {
                if (!Test.isRunningTest()) {
                    return new ContentDocumentLinkSelector();
                } else {
                    return new MockContentDocumentLinkSelector();
                }
            }
        }
        return null;
    }

    public IElementaryPolicySelector getElementaryPolicySelector(
        SObjectType sObjectType
    ) {
        switch on String.valueOf(sObjectType) {
            when 'ProFin__Elementary_Policy__c' {
                if (!Test.isRunningTest()) {
                    return new ElementaryPolicySelector();
                } else {
                    return new MockElementaryPolicySelector();
                }
            }
        }
        return null;
    }

    public ILifePolicySelector getLifePolicySelector(SObjectType sObjectType) {
        switch on String.valueOf(sObjectType) {
            when 'ProFin__Life_Policy__c' {
                if (!Test.isRunningTest()) {
                    return new LifePolicySelector();
                } else {
                    return new MockLifePolicySelector();
                }
            }
        }
        return null;
    }

    public IProductSelector getProductSelector(SObjectType sObjectType) {
        switch on String.valueOf(sObjectType) {
            when 'ProFin__Product__c' {
                if (!Test.isRunningTest()) {
                    return new ProductSelector();
                } else {
                    return new MockProductSelector();
                }
            }
        }
        return null;
    }

    public ILifeApplicationSelector getLifeApplicationSelector(
        SObjectType sObjectType
    ) {
        switch on String.valueOf(sObjectType) {
            when 'ProFin__Life_Application__c' {
                if (!Test.isRunningTest()) {
                    return new LifeApplicationSelector();
                } else {
                    return new MockLifeApplicationSelector();
                }
            }
        }
        return null;
    }

    public IMortgageConsultSelector getMortgageConsultSelector() {
        if (!Test.isRunningTest()) {
            return new MortgageConsultSelector();
        } else {
            return new MockMortgageConsultSelector();
        }
    }

    public IMortgageBankAccountSelector getMortgageBankAccountSelector() {
        if (!Test.isRunningTest()) {
            return new MortgageBankAccountSelector();
        } else {
            return new MockMortgageBankAccountSelector();
        }
    }

    public IMortgageEmploymentSelector getMortgageEmploymentSelector() {
        if (!Test.isRunningTest()) {
            return new MortgageEmploymentSelector();
        } else {
            return new MockMortgageEmploymentSelector();
        }
    }

    public IMortgageBorrowerSelector getMortgageBorrowerSelector() {
        if (!Test.isRunningTest()) {
            return new MortgageBorrowerSelector();
        } else {
            return new MockMortgageBorrowerSelector();
        }
    }

    public IMortgageObligationSelector getMortgageObligationSelector() {
        if (!Test.isRunningTest()) {
            return new MortgageObligationSelector();
        } else {
            return new MockMortgageObligationSelector();
        }
    }
}