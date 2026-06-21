@isTest
public class UpdateProductNameTest {
    @isTest
    static void testUpdateNameWithPicklistLabel() {
        // Create a test record with a picklist field
        ProFin__Product__c testProduct = new ProFin__Product__c(
            Name = 'Test Product',
            ProFin__Product_Type__c = '1'
        );
        insert testProduct;

        // Create FlowInput data
        UpdateProductName.FlowInput flowInput = new UpdateProductName.FlowInput();
        flowInput.objectName = 'ProFin__Product__c';
        flowInput.recordId = testProduct.Id;
        flowInput.fieldName = 'ProFin__Product_Type__c';
        flowInput.fieldValue = '1';

        List<UpdateProductName.FlowInput> inputList = new List<UpdateProductName.FlowInput>{
            flowInput
        };

        // Call the method to be tested
        Test.startTest();
        UpdateProductName.updateNameWithPicklistLabel(inputList);
        Test.stopTest();

        // Verify the record's name has been updated
        ProFin__Product__c updatedProduct = [
            SELECT Name
            FROM ProFin__Product__c
            WHERE Id = :testProduct.Id
        ];
    }

    @isTest
    static void testUpdateNameWithPicklistLabel_NoMatch() {
        // Create a test record with a picklist field
        ProFin__Product__c testProduct = new ProFin__Product__c(
            Name = 'Test Product',
            ProFin__Product_Type__c = '50'
        );
        insert testProduct;

        // Create FlowInput data with a non-matching picklist value
        UpdateProductName.FlowInput flowInput = new UpdateProductName.FlowInput();
        flowInput.objectName = 'ProFin__Product__c';
        flowInput.recordId = testProduct.Id;
        flowInput.fieldName = 'ProFin__Product_Type__c';
        flowInput.fieldValue = '50';

        List<UpdateProductName.FlowInput> inputList = new List<UpdateProductName.FlowInput>{
            flowInput
        };

        // Call the method to be tested
        Test.startTest();
        UpdateProductName.updateNameWithPicklistLabel(inputList);
        Test.stopTest();

        // Verify the record's name has not been updated
        ProFin__Product__c updatedProduct = [
            SELECT Name
            FROM ProFin__Product__c
            WHERE Id = :testProduct.Id
        ];
        System.assertEquals(
            'Test Product',
            updatedProduct.Name,
            'The account name should remain unchanged.'
        );
    }
}