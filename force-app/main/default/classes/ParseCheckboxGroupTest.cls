@isTest
class ParseCheckboxGroupTest {
    @isTest
    static void testParseValuesIntoCollectionWithNonEmptyValues() {
        //Arrange
        List<String> values = new List<String>{ 'one;two;three' };

        //Act
        List<List<String>> returnedValues = ParseCheckboxGroup.parseValuesIntoCollection(
            values
        );

        //Assert
        Assert.areEqual(
            3,
            returnedValues[0].size(),
            'The inner list should have a size of 3'
        );
    }

    @isTest
    static void testParseValuesIntoCollectionWithEmptyStringValues() {
        //Arrange
        List<String> values = new List<String>{ '' };

        //Act
        List<List<String>> returnedValues = ParseCheckboxGroup.parseValuesIntoCollection(
            values
        );

        //Assert
        Assert.areEqual(
            0,
            returnedValues[0].size(),
            'The inner list should have a size of 0'
        );
    }

    @isTest
    static void testParseValuesIntoCollectionWithEmptyList() {
        //Arrange
        List<String> values = new List<String>();

        //Act
        List<List<String>> returnedValues = ParseCheckboxGroup.parseValuesIntoCollection(
            values
        );

        //Assert
        Assert.areEqual(
            null,
            returnedValues,
            'The parseSelectedValues method should should return a null value'
        );
    }
}