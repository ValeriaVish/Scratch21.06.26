/**
 * Populates a "report" property in Lightning App Builder with a dropdown of the
 * org's reports — mirroring the report picker of the standard Report Chart.
 *
 * The stored value is the report's API Name (DeveloperName, namespace-prefixed
 * when applicable) rather than its Id, so a page using the component stays
 * portable across sandbox/production — exactly how flexipage:reportChart works.
 */
public with sharing class ReportCatalogPicklist extends VisualEditor.DynamicPickList {

    public override VisualEditor.DataRow getDefaultValue() {
        return null;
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