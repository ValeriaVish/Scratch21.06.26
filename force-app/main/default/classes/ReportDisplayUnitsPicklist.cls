/**
 * Supplies the "יחידות תצוגה" (display units) dropdown for the Report in Number
 * component in Lightning App Builder, with Hebrew labels mapped to the tokens
 * the LWC understands ('full' / 'shortened').
 */
public with sharing class ReportDisplayUnitsPicklist extends VisualEditor.DynamicPickList {

    public override VisualEditor.DataRow getDefaultValue() {
        return new VisualEditor.DataRow('מספר מלא', 'full');
    }

    public override VisualEditor.DynamicPickListRows getValues() {
        VisualEditor.DynamicPickListRows rows = new VisualEditor.DynamicPickListRows();
        rows.addRow(new VisualEditor.DataRow('מספר מלא', 'full'));
        rows.addRow(new VisualEditor.DataRow('מספר מקוצר', 'shortened'));
        return rows;
    }
}