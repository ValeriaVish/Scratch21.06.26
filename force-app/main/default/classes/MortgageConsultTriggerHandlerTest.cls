@isTest
class MortgageConsultTriggerHandlerTest {
    @isTest
    static void testAfterInsert() {
        //Arrange
        List<Mortgage_Consult__c> mortgageConsults = new List<Mortgage_Consult__c>{
            new Mortgage_Consult__c(
                Id = TestUtility.getFakeId(
                    Mortgage_Consult__c.getSObjectType()
                ),
                Status__c = 'Design',
                Meeting_Time__c = System.today().addDays(3),
                Design_User__c = TestUtility.getFakeId(User.getSObjectType())
            ),
            new Mortgage_Consult__c(
                Id = TestUtility.getFakeId(Mortgage_Consult__c.getSObjectType())
            )
        };

        DMLFactory dmlFactory = DMLFactory.getInstance().withMocks;

        MockProvider mockProvider = MockUtil.getinstance(
            new Map<String, Object>{ 'handleEvents' => null }
        );
        IMortgageConsultEventHelper mockedMortgageConsultEventHelper = (IMortgageConsultEventHelper) MockUtil.createMock(
            IMortgageConsultEventHelper.class,
            mockProvider
        );

        MortgageConsultTriggerHandler.setMortgageConsultEventHelperWithMocks(
            mockedMortgageConsultEventHelper
        );

        //Act
        new MortgageConsultTriggerHandler(dmlFactory)
            .afterInsert(
                (List<SObject>) mortgageConsults,
                new Map<Id, SObject>(mortgageConsults)
            );

        //Assert
        Assert.areEqual(
            1,
            mockProvider.getInvocationCount('handleEvents'),
            'handleEvents method should be invoked only once'
        );
    }

    @isTest
    static void testAfterInsertPositive() {
        //Arrange
        String id = TestUtility.getFakeId(Mortgage_Consult__c.getSObjectType());

        List<Mortgage_Consult__c> oldMortgageConsults = new List<Mortgage_Consult__c>{
            new Mortgage_Consult__c(Id = id, Status__c = 'Send To Banks')
        };

        List<Mortgage_Consult__c> newMortgageConsults = new List<Mortgage_Consult__c>{
            new Mortgage_Consult__c(
                Id = id,
                Status__c = 'Design',
                Meeting_Time__c = System.today().addDays(3),
                Design_User__c = TestUtility.getFakeId(User.getSObjectType())
            )
        };

        DMLFactory dmlFactory = DMLFactory.getInstance().withMocks;

        MockProvider mockProvider = MockUtil.getinstance(
            new Map<String, Object>{ 'handleEvents' => null }
        );
        IMortgageConsultEventHelper mockedMortgageConsultEventHelper = (IMortgageConsultEventHelper) MockUtil.createMock(
            IMortgageConsultEventHelper.class,
            mockProvider
        );

        MortgageConsultTriggerHandler.setMortgageConsultEventHelperWithMocks(
            mockedMortgageConsultEventHelper
        );

        //Act
        new MortgageConsultTriggerHandler(dmlFactory)
            .afterUpdate(
                new Map<Id, SObject>(newMortgageConsults),
                new Map<Id, SObject>(oldMortgageConsults)
            );

        //Assert
        Assert.areEqual(
            1,
            mockProvider.getInvocationCount('handleEvents'),
            'handleEvents method should be invoked only once'
        );
    }

    @isTest
    static void testAfterInsertNegative() {
        //Arrange
        String id = TestUtility.getFakeId(Mortgage_Consult__c.getSObjectType());
        List<Mortgage_Consult__c> oldMortgageConsults = new List<Mortgage_Consult__c>{
            new Mortgage_Consult__c(Id = id, Status__c = 'Design')
        };

        List<Mortgage_Consult__c> newMortgageConsults = new List<Mortgage_Consult__c>{
            new Mortgage_Consult__c(Id = id, Status__c = 'Design')
        };

        DMLFactory dmlFactory = DMLFactory.getInstance().withMocks;

        MockProvider mockProvider = MockUtil.getinstance(
            new Map<String, Object>{ 'handleEvents' => null }
        );
        IMortgageConsultEventHelper mockedMortgageConsultEventHelper = (IMortgageConsultEventHelper) MockUtil.createMock(
            IMortgageConsultEventHelper.class,
            mockProvider
        );

        MortgageConsultTriggerHandler.setMortgageConsultEventHelperWithMocks(
            mockedMortgageConsultEventHelper
        );

        //Act
        new MortgageConsultTriggerHandler(dmlFactory)
            .afterUpdate(
                new Map<Id, SObject>(newMortgageConsults),
                new Map<Id, SObject>(oldMortgageConsults)
            );

        //Assert
        Assert.areEqual(
            0,
            mockProvider.getInvocationCount('handleEvents'),
            'handleEvents method should be invoked only once'
        );
    }
}