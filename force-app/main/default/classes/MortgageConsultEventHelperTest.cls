@isTest
class MortgageConsultEventHelperTest {
    @isTest
    static void testHandleEvents() {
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
                Id = TestUtility.getFakeId(
                    Mortgage_Consult__c.getSObjectType()
                ),
                Status__c = 'First Signature',
                Signning_Time__c = System.today().addDays(5),
                Sign_Contract_User__c = TestUtility.getFakeId(
                    User.getSObjectType()
                )
            ),
            new Mortgage_Consult__c(
                Id = TestUtility.getFakeId(Mortgage_Consult__c.getSObjectType())
            ),
            new Mortgage_Consult__c(
                Id = TestUtility.getFakeId(Mortgage_Consult__c.getSObjectType())
            )
        };

        IDML dml = DMLFactory.getInstance().withMocks.dml;

        //Act
        new MortgageConsultEventHelper().handleEvents(mortgageConsults, dml);

        //Assert
        Assert.areEqual(
            4,
            DMLMock.insertedRecords.size(),
            'In total 4 records are supposed to be inserted which did not happen. Two \'Event\' object records and two \'EventRelation\' object records should have been inserted'
        );
    }
}