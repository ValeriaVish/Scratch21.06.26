@IsTest
public class TestUtility {
    private static Integer startingNumber = 1;

    public static String getFakeId(Schema.SObjectType sObjectType) {
        String result = String.valueOf(startingNumber++);
        String keyPrefix = sObjectType.getDescribe().getKeyPrefix();
        if (keyPrefix == null) {
            switch on sObjectType.getDescribe().getAssociateEntityType() {
                when 'History' {
                    keyPrefix = '017';
                }
                when 'Share' {
                    keyPrefix = '02c';
                }
            }
        }
        return keyPrefix + '0'.repeat(12 - result.length()) + result;
    }

    public static SObject getFakeId(SObject objectInstance) {
        if (objectInstance.Id == null) {
            objectInstance.Id = getFakeId(objectInstance.getSObjectType());
        }
        return objectInstance;
    }

    public static void getFakeIds(List<SObject> records) {
        for (SObject record : records) {
            if (record.Id == null) {
                getFakeId(record);
            }
        }
    }

    @IsTest
    static void generatesFakeHistoryIds() {
        Assert.isNotNull(getFakeId(LeadHistory.SObjectType));
    }

    @IsTest
    static void generatesFakeShareRecords() {
        Assert.isNotNull(getFakeId(LeadShare.SObjectType));
    }
}