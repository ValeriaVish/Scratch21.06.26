public interface ISelector {
    String generateFieldNames(List<Schema.SObjectField> fieldsToSelect);
}