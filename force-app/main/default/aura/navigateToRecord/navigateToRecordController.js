({
    invoke: function (component, event, helper) {
        $A.get('e.force:closeQuickAction').fire();

        var recordId = component.get('v.recordId');
        var redirect = $A.get('e.force:navigateToSObject');
        redirect.setParams({
            recordId: recordId
        });
        redirect.fire();
    }
});