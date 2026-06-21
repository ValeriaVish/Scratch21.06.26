public virtual class BaseSelector implements ISelector {
    public String generateFieldNames(List<Schema.SObjectField> fieldsToSelect) {
        List<String> fieldNames = new List<String>();
        for (Schema.SObjectField field : fieldsToSelect) {
            fieldNames.add(field.getDescribe().getName());
        }
        return String.join(fieldNames, ',');
    }
}