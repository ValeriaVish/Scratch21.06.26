/**
 * Populates the "דוח" property of the Report in Numbers component in Lightning
 * App Builder with a dropdown of the org's reports — mirroring the report
 * picker of the standard Report Chart component.
 *
 * The stored value is the report's API Name (DeveloperName, namespace-prefixed
 * when applicable) rather than its Id, so a page using this component stays
 * portable across sandbox/production — exactly how flexipage:reportChart works.
 */
// "without sharing": this list only populates the design-time report picker in
// App Builder, so it must show every report to whoever is configuring the page
// — not just the folders that admin happens to have share access to. (At
// runtime the component still runs the chosen report "with sharing", so each
// viewer's own access is respected.) A "with sharing" list returned a partial
// or empty dropdown for editors lacking folder access, which blanked the saved
// value and made the component look broken.
public without sharing class ReportInNumbersPicklist extends VisualEditor.DynamicPickList {

    public override VisualEditor.DataRow getDefaultValue() {
        return null;
    }

    /**
     * Accept whatever report was already saved on the page, even if it isn't in
     * the list getValues() returns at this exact moment.
     *
     * App Builder calls this to decide whether to keep a stored value. The
     * default behavior re-runs getValues() and clears the value when it can't
     * find a match right then — which, for a dynamic report list, blanks the
     * "דוח" field (and marks the required component "Invalid") on page reload
     * even though the report is perfectly valid. Returning true unconditionally
     * tells App Builder to trust the saved value; the LWC itself handles a
     * stale/deleted report gracefully at runtime (it shows "הדוח לא נמצא").
     */
    public override Boolean isValid(Object attributeValue) {
        return true;
    }

    public override VisualEditor.DynamicPickListRows getValues() {
        VisualEditor.DynamicPickListRows rows = new VisualEditor.DynamicPickListRows();

        for (Report r : [
            SELECT Name, DeveloperName, FolderName, NamespacePrefix
            FROM Report
            ORDER BY FolderName NULLS FIRST, Name
            LIMIT 2000
        ]) {
            String apiName = (r.NamespacePrefix != null ? r.NamespacePrefix + '__' : '') + r.DeveloperName;
            String label = (String.isNotBlank(r.FolderName) ? r.FolderName + ' / ' : '') + r.Name;
            rows.addRow(new VisualEditor.DataRow(label, apiName));
        }
        return rows;
    }
}