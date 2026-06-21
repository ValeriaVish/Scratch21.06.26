/**
 * @description This class handles the trigger operations all trigger handlers classes must inherit it.
 *
 * @author Mohamed Ahmed
 * @since 23-04-2024
 */

public virtual class TriggerHandler {
    @TestVisible
    private static TriggerOperation triggerContext;

    /**
     * This run method handles the logic for invoking the correct or necessary method for the operation type.
     */
    public void run() {
        TriggerOperation context = triggerContext != null
            ? triggerContext
            : Trigger.operationType;
        switch on context {
            when BEFORE_INSERT {
                this.beforeInsert(Trigger.New);
            }
            when BEFORE_UPDATE {
                this.beforeUpdate(Trigger.NewMap, Trigger.OldMap);
            }
            when BEFORE_DELETE {
                this.beforeDelete(Trigger.Old, Trigger.OldMap);
            }
            when AFTER_INSERT {
                this.afterInsert(Trigger.New, Trigger.NewMap);
            }
            when AFTER_UPDATE {
                this.afterUpdate(Trigger.NewMap, Trigger.OldMap);
            }
            when AFTER_DELETE {
                this.afterDelete(Trigger.OldMap);
            }
            when AFTER_UNDELETE {
                this.afterUndelete(Trigger.New, Trigger.NewMap);
            }
        }
    }

    /**
     * The methods are all possible methods for a trigger. Override the necessary methods in the trigger handler.
     */
    protected virtual void beforeInsert(List<SObject> newRecordList) {
        return;
    }
    protected virtual void beforeUpdate(
        Map<Id, SObject> newRecordMap,
        Map<Id, SObject> oldRecordMap
    ) {
        return;
    }
    protected virtual void beforeDelete(
        List<SObject> oldRecordList,
        Map<Id, SObject> oldRecordMap
    ) {
        return;
    }
    protected virtual void afterInsert(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        return;
    }
    protected virtual void afterUpdate(
        Map<Id, SObject> newRecordMap,
        Map<Id, SObject> oldRecordMap
    ) {
        return;
    }
    protected virtual void afterDelete(Map<Id, SObject> oldRecordMap) {
        return;
    }
    protected virtual void afterUndelete(
        List<SObject> newRecordList,
        Map<Id, SObject> newRecordMap
    ) {
        return;
    }
}