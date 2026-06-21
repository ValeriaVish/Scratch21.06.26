({
    onRender: function (component, event, helper) {
        if (component._maximized) return;
        component._maximized = true;
        window.setTimeout(
            $A.getCallback(function () {
                var maximizeBtn = document.querySelector(
                    'button.slds-button[title="Maximize"]'
                );
                if (maximizeBtn) {
                    maximizeBtn.click();
                }
            }),
            300
        );
    },
    onClose: function (component, event, helper) {
        $A.get('e.force:closeQuickAction').fire();
    }
});