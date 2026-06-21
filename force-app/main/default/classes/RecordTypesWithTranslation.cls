public without sharing class RecordTypesWithTranslation {
    @InvocableMethod(
        label='Get Record Types With Translation'
        description='Returns Record Types With Translations'
    )
    public static List<List<RecordType>> getRecordTypes(
        List<Request> objectNames
    ) {
        List<RecordType> recordTypes = [
            SELECT Id, toLabel(Name), toLabel(Description)
            FROM RecordType
            WHERE
                SobjectType = :objectNames[0].objectName
                AND DeveloperName != 'Bafi'
                AND IsActive = TRUE
            WITH SYSTEM_MODE
        ];

        return new List<List<RecordType>>{ recordTypes };
    }

    public class Request {
        @InvocableVariable(label='Object Name' required=true)
        public String objectName;
    }
}