public virtual class DMLMock extends DML {
    public static List<SObject> insertedRecords = new List<SObject>();
    public static List<SObject> upsertedRecords = new List<SObject>();
    public static List<SObject> updatedRecords = new List<SObject>();
    public static List<SObject> deletedRecords = new List<SObject>();
    public static List<SObject> undeletedRecords = new List<SObject>();
    public static List<SObject> publishedRecords = new List<SObject>();

    public override List<Database.SaveResult> doInsert(List<SObject> records) {
        TestUtility.getFakeIds(records);
        insertedRecords.addAll(records);
        return (List<Database.SaveResult>) createDatabaseResults(
            Database.SaveResult.class,
            records
        );
    }

    public override List<Database.SaveResult> doUpdate(List<SObject> records) {
        updatedRecords.addAll(records);
        return (List<Database.SaveResult>) createDatabaseResults(
            Database.SaveResult.class,
            records
        );
    }

    public override List<Database.UpsertResult> doUpsert(
        List<SObject> records
    ) {
        TestUtility.getFakeIds(records);
        upsertedRecords.addAll(records);
        return (List<Database.UpsertResult>) createDatabaseResults(
            Database.UpsertResult.class,
            records
        );
    }
    public override List<Database.UpsertResult> doUpsert(
        List<SObject> records,
        Schema.SObjectField field
    ) {
        return this.doUpsert(records);
    }

    public override List<Database.UndeleteResult> doUndelete(
        List<SObject> records
    ) {
        undeletedRecords.addAll(records);
        return (List<Database.UndeleteResult>) createDatabaseResults(
            Database.UndeleteResult.class,
            records
        );
    }

    public override List<Database.DeleteResult> doDelete(
        List<SObject> records
    ) {
        if (records?.isEmpty() == false) {
            deletedRecords.addAll(records);
        }
        return (List<Database.DeleteResult>) createDatabaseResults(
            Database.DeleteResult.class,
            records
        );
    }

    public override List<Database.DeleteResult> doHardDelete(
        List<SObject> records
    ) {
        return this.doDelete(records);
    }

    public override Database.SaveResult publish(SObject event) {
        publishedRecords.add(event);
        return (Database.SaveResult) createDatabaseResult(
            Database.SaveResult.class,
            event
        );
    }
    public override List<Database.SaveResult> publish(List<SObject> events) {
        publishedRecords.addAll(events);
        return (List<Database.SaveResult>) createDatabaseResults(
            Database.SaveResult.class,
            events
        );
    }

    public static RecordsWrapper inserted {
        get {
            return new RecordsWrapper(insertedRecords);
        }
    }

    public static RecordsWrapper upserted {
        get {
            return new RecordsWrapper(upsertedRecords);
        }
    }

    public static RecordsWrapper updated {
        get {
            return new RecordsWrapper(updatedRecords);
        }
    }

    public static RecordsWrapper deleted {
        get {
            return new RecordsWrapper(deletedRecords);
        }
    }

    public static RecordsWrapper undeleted {
        get {
            return new RecordsWrapper(undeletedRecords);
        }
    }

    public static RecordsWrapper published {
        get {
            return new RecordsWrapper(publishedRecords);
        }
    }

    public class RecordsWrapper {
        List<SObject> recordList;
        private RecordsWrapper(List<SObject> recordList) {
            this.recordList = recordList;
        }

        public RecordsWrapper ofType(Schema.SObjectType sObjectType) {
            return new RecordsWrapper(
                this.getRecordsMatchingType(recordList, sObjectType)
            );
        }

        public RecordsWrapper accounts {
            get {
                return this.ofType(Schema.Account.SObjectType);
            }
        }

        public RecordsWrapper leads {
            get {
                return this.ofType(Schema.Lead.SObjectType);
            }
        }

        public RecordsWrapper contacts {
            get {
                return this.ofType(Schema.Contact.SObjectType);
            }
        }

        public RecordsWrapper opportunities {
            get {
                return this.ofType(Schema.Opportunity.SObjectType);
            }
        }

        public RecordsWrapper tasks {
            get {
                return this.ofType(Schema.Task.SObjectType);
            }
        }

        public List<SObject> records {
            get {
                return recordList;
            }
        }

        public Boolean hasId(Id recordId) {
            return this.hasId(recordId, 'Id');
        }

        public Boolean hasId(Id relatedId, Schema.SObjectField idField) {
            return this.hasId(relatedId, idField.getDescribe().getName());
        }

        private Boolean hasId(Id relatedId, String idFieldName) {
            for (SObject record : this.recordList) {
                if (record.get(idFieldName) == relatedId) {
                    return true;
                }
            }
            return false;
        }

        public Integer size() {
            return this.recordList.size();
        }

        public SObject singleOrDefault {
            get {
                if (recordList.size() > 1) {
                    throw new IllegalArgumentException(
                        'More than one value in records list'
                    );
                }
                return recordList.size() == 0 ? null : recordList[0];
            }
        }

        public SObject firstOrDefault {
            get {
                if (recordList.size() > 0) {
                    return recordList[0];
                }
                return null;
            }
        }

        private List<SObject> getRecordsMatchingType(
            List<SObject> records,
            Schema.SObjectType sObjectType
        ) {
            List<SObject> matchingRecords = new List<SObject>();
            for (SObject record : records) {
                if (record.getSObjectType() == sObjectType) {
                    matchingRecords.add(record);
                }
            }
            return matchingRecords;
        }
    }

    private static List<Object> createDatabaseResults(
        Type clazz,
        List<SObject> records
    ) {
        List<Object> results = (List<Object>) Type.forName(
                'List<' + clazz.getName() + '>'
            )
            .newInstance();
        for (SObject record : records) {
            results.add(createDatabaseResult(clazz, record));
        }
        return results;
    }

    private static Object createDatabaseResult(Type clazz, SObject record) {
        return JSON.deserialize(
            '{"success": true, "id": "' + record.Id + '"}',
            clazz
        );
    }
}