@isTest
class RecordTypesWithTranslationTest {
    @isTest
    static void testGetRecordTypes() {
        //Arrange
        RecordTypesWithTranslation.Request request = new RecordTypesWithTranslation.Request();
        request.objectName = 'Finance_Consult__c';
        //Act
        List<List<RecordType>> recordTypesList = RecordTypesWithTranslation.getRecordTypes(
            new List<RecordTypesWithTranslation.Request>{ request }
        );

        //Assert
        Assert.areEqual(
            1,
            recordTypesList.size(),
            'Only one List should containing record types should be returned!'
        );
    }
}