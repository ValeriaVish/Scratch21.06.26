@isTest
class BaseSelectorTest {
    @isTest
    static void testGenerateFieldNames() {
        //Act
        String fieldNames = new BaseSelector()
            .generateFieldNames(
                new List<Schema.SObjectField>{ Contact.Id, Contact.LastName }
            );

        //Assert
        Assert.areEqual(
            'Id,LastName',
            fieldNames,
            'Field names were correctly concatenated!'
        );
    }
}