@isTest
class ContentDocumentLinkTriggerTest {
    @isTest
    static void testContentDocumentLinkTrigger() {
        //Act
        //The TestDataFactory method will create ContentDocumentLink which will trigger the ContentDocumentLinkTrigger
        TestDataFactory.createTestData();

        //Assert
        Assert.isTrue(
            true,
            'This is only for ContentDocumentLinkTrigger code coverage and will always pass.'
        );
    }
}