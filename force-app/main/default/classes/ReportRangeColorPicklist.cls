/**
 * Supplies the range-color dropdowns ("צבע טווח...") for the Report in Number
 * component in Lightning App Builder, with Hebrew labels mapped to the color
 * tokens the LWC maps to hex values.
 */
public with sharing class ReportRangeColorPicklist extends VisualEditor.DynamicPickList {

    public override VisualEditor.DataRow getDefaultValue() {
        return null;
    }

    public override VisualEditor.DynamicPickListRows getValues() {
        VisualEditor.DynamicPickListRows rows = new VisualEditor.DynamicPickListRows();
        rows.addRow(new VisualEditor.DataRow('אדום', 'red'));
        rows.addRow(new VisualEditor.DataRow('כתום', 'orange'));
        rows.addRow(new VisualEditor.DataRow('ירוק', 'green'));
        rows.addRow(new VisualEditor.DataRow('כחול', 'blue'));
        rows.addRow(new VisualEditor.DataRow('אפור', 'gray'));
        return rows;
    }
}