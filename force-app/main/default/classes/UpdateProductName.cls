public with sharing class UpdateProductName {
    @InvocableMethod
    public static void updateNameWithPicklistLabel(List<FlowInput> inputList) {
        String picklistLabel = '';
        String recordId = '';
        Schema.SObjectType objectType = null;
        for (FlowInput input : inputList) {
            // Describe the SObject
            recordId = input.recordId;
            objectType = Schema.getGlobalDescribe().get(input.objectName);
            Schema.DescribeSObjectResult describeResult = objectType.getDescribe();

            // Get the field map for the SObject
            Map<String, Schema.SObjectField> fieldMap = describeResult.fields.getMap();
            Schema.SObjectField field = fieldMap.get(input.fieldName);

            // Describe the field to get its metadata
            Schema.DescribeFieldResult fieldDescribe = field.getDescribe();

            // Get the picklist values
            List<Schema.PicklistEntry> picklistEntries = fieldDescribe.getPicklistValues();

            // Iterate through the picklist values to find the matching API name
            for (Schema.PicklistEntry entry : picklistEntries) {
                if (entry.getValue() == input.fieldValue) {
                    picklistLabel = entry.getLabel();
                    break;
                }
            }
        }

        // Update the record with the new name
        if (!String.isEmpty(picklistLabel)) {
            SObject recordToUpdate = objectType.newSObject();
            recordToUpdate.put('Id', recordId);
            recordToUpdate.put('Name', picklistLabel);
            update as user recordToUpdate;
        }
    }

    public class FlowInput {
        @InvocableVariable(required=true)
        public String objectName;

        @InvocableVariable(required=true)
        public String recordId;

        @InvocableVariable(required=true)
        public String fieldName;

        @InvocableVariable(required=true)
        public String fieldValue;
    }
}