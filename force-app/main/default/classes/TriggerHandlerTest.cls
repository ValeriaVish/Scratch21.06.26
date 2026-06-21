@isTest
private class TriggerHandlerTest {
    @isTest
    static void beforeInsert() {
        TriggerHandler.triggerContext = TriggerOperation.BEFORE_INSERT;

        TestTriggerHandler testTriggerHandler = new TestTriggerHandler();
        testTriggerHandler.run();

        Assert.areEqual(
            TriggerOperation.BEFORE_INSERT,
            testTriggerHandler.operationType,
            'OperationType should be \'BEFORE_INSERT\''
        );
    }

    @isTest
    static void beforeUpdate() {
        TriggerHandler.triggerContext = TriggerOperation.BEFORE_UPDATE;

        TestTriggerHandler testTriggerHandler = new TestTriggerHandler();
        testTriggerHandler.run();

        Assert.areEqual(
            TriggerOperation.BEFORE_UPDATE,
            testTriggerHandler.operationType,
            'OperationType should be \'BEFORE_UPDATE\''
        );
    }

    @isTest
    static void beforeDelete() {
        TriggerHandler.triggerContext = TriggerOperation.BEFORE_DELETE;

        TestTriggerHandler testTriggerHandler = new TestTriggerHandler();
        testTriggerHandler.run();

        Assert.areEqual(
            TriggerOperation.BEFORE_DELETE,
            testTriggerHandler.operationType,
            'OperationType should be \'BEFORE_DELETE\''
        );
    }

    @isTest
    static void afterInsert() {
        TriggerHandler.triggerContext = TriggerOperation.AFTER_INSERT;

        TestTriggerHandler testTriggerHandler = new TestTriggerHandler();
        testTriggerHandler.run();

        Assert.areEqual(
            TriggerOperation.AFTER_INSERT,
            testTriggerHandler.operationType,
            'OperationType should be \'AFTER_INSERT\''
        );
    }

    @isTest
    static void afterUpdate() {
        TriggerHandler.triggerContext = TriggerOperation.AFTER_UPDATE;

        TestTriggerHandler testTriggerHandler = new TestTriggerHandler();
        testTriggerHandler.run();

        Assert.areEqual(
            TriggerOperation.AFTER_UPDATE,
            testTriggerHandler.operationType,
            'OperationType should be \'AFTER_UPDATE\''
        );
    }

    @isTest
    static void afterDelete() {
        TriggerHandler.triggerContext = TriggerOperation.AFTER_DELETE;

        TestTriggerHandler testTriggerHandler = new TestTriggerHandler();
        testTriggerHandler.run();

        Assert.areEqual(
            TriggerOperation.AFTER_DELETE,
            testTriggerHandler.operationType,
            'OperationType should be \'AFTER_DELETE\''
        );
    }

    @isTest
    static void afterUndelete() {
        TriggerHandler.triggerContext = TriggerOperation.AFTER_UNDELETE;

        TestTriggerHandler testTriggerHandler = new TestTriggerHandler();
        testTriggerHandler.run();

        Assert.areEqual(
            TriggerOperation.AFTER_UNDELETE,
            testTriggerHandler.operationType,
            'OperationType should be \'AFTER_UNDELETE\''
        );
    }

    private class TestTriggerHandler extends TriggerHandler {
        @TestVisible
        protected TriggerOperation operationType { get; private set; }

        @TestVisible
        protected override void beforeInsert(List<SObject> newRecordList) {
            this.operationType = TriggerOperation.BEFORE_INSERT;
        }
        @TestVisible
        protected override void beforeUpdate(
            Map<Id, SObject> newRecordMap,
            Map<Id, SObject> oldRecordMap
        ) {
            this.operationType = TriggerOperation.BEFORE_UPDATE;
        }
        @TestVisible
        protected override void beforeDelete(
            List<SObject> oldRecordList,
            Map<Id, SObject> oldRecordMap
        ) {
            this.operationType = TriggerOperation.BEFORE_DELETE;
        }
        @TestVisible
        protected override void afterInsert(
            List<SObject> newRecordList,
            Map<Id, SObject> newRecordMap
        ) {
            this.operationType = TriggerOperation.AFTER_INSERT;
        }
        @TestVisible
        protected override void afterUpdate(
            Map<Id, SObject> newRecordMap,
            Map<Id, SObject> oldRecordMap
        ) {
            this.operationType = TriggerOperation.AFTER_UPDATE;
        }
        @TestVisible
        protected override void afterDelete(Map<Id, SObject> oldRecordMap) {
            this.operationType = TriggerOperation.AFTER_DELETE;
        }
        @TestVisible
        protected override void afterUndelete(
            List<SObject> newRecordList,
            Map<Id, SObject> newRecordMap
        ) {
            this.operationType = TriggerOperation.AFTER_UNDELETE;
        }
    }
}