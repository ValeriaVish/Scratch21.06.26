public with sharing class ReportTableController {

    /**
     * Runs a report synchronously (with detail rows) and returns its columns
     * and rows, so a Home/App page LWC can render the report as a table with a
     * link to the full report.
     *
     * Runs in the context of the running user (with sharing), so the report's
     * saved filters and scope (e.g. "My records") are honored per viewer.
     *
     * @param reportIdentifier  a 15/18-char report Id, OR a report API Name
     *                          (DeveloperName, optionally namespace-prefixed).
     * @param rowLimit          max detail rows to return (defaults to 50).
     * @param columnsCsv        optional comma-separated list of columns to show,
     *                          by label or API name, in display order. Blank
     *                          shows every column in the report's own order.
     *
     * Not cacheable: the component loads imperatively on every page load so the
     * table always reflects current data.
     */
    @AuraEnabled
    public static TableResult getReportTable(String reportIdentifier, Integer rowLimit, String columnsCsv) {
        TableResult res = new TableResult();

        if (String.isBlank(reportIdentifier)) {
            res.error = 'לא הוגדר דוח';
            return res;
        }

        Id reportId = resolveReportId(reportIdentifier.trim());
        if (reportId == null) {
            res.error = 'הדוח לא נמצא: ' + reportIdentifier;
            return res;
        }
        res.reportId = reportId;

        try {
            Reports.ReportResults results = Reports.ReportManager.runReport(reportId, true);
            res.reportName = results.getReportMetadata().getName();

            List<String> detailColumns = results.getReportMetadata().getDetailColumns();
            Map<String, Reports.DetailColumn> colInfo =
                results.getReportExtendedMetadata().getDetailColumnInfo();

            // Decide which detail columns to show, in display order. A blank
            // "columns" config shows them all (report order); a list of labels
            // or API names restricts and re-orders them.
            List<Integer> selectedIdx = selectColumns(columnsCsv, detailColumns, colInfo);
            if (selectedIdx == null) {
                res.error = buildColumnHelp(detailColumns, colInfo);
                return res;
            }

            for (Integer i : selectedIdx) {
                Reports.DetailColumn dc = colInfo.get(detailColumns[i]);
                res.columns.add(dc != null ? dc.getLabel() : detailColumns[i]);
                // Map the field's report data type to a lightning-datatable
                // column type so email/url/phone cells render as clickable
                // links; everything else stays plain text.
                res.columnTypes.add(dc != null ? dataTypeToCellType(dc.getDataType()) : 'text');
            }

            // Collect detail rows from every fact in the map. Tabular reports
            // keep all rows under the grand-total key ('T!T'); summary/matrix
            // reports distribute them across grouping keys (and 'T!T' is empty),
            // so iterating all facts covers every report format.
            Integer max = (rowLimit == null || rowLimit <= 0) ? 50 : rowLimit;
            Integer total = 0;

            for (Reports.ReportFact f : results.getFactMap().values()) {
                Reports.ReportFactWithDetails fwd = (Reports.ReportFactWithDetails) f;
                for (Reports.ReportDetailRow row : fwd.getRows()) {
                    total++;
                    if (res.rows.size() < max) {
                        List<Reports.ReportDataCell> dataCells = row.getDataCells();
                        List<String> cells = new List<String>();
                        // Parallel list of record Ids per cell. A record-name or
                        // lookup cell carries the record Id as its value (distinct
                        // from the displayed label), letting the component link the
                        // cell to the record. Non-record cells contribute ''.
                        List<String> ids = new List<String>();
                        for (Integer i : selectedIdx) {
                            Reports.ReportDataCell cell = i < dataCells.size() ? dataCells[i] : null;
                            cells.add(cell != null ? cell.getLabel() : '');
                            ids.add(cellRecordId(cell));
                        }
                        res.rows.add(cells);
                        res.links.add(ids);
                    }
                }
            }
            res.totalRows = total;
        } catch (Exception e) {
            res.error = e.getMessage();
        }
        return res;
    }

    // Returns the indices of the detail columns to display, in display order.
    // Blank input → all columns. A list of labels / API names (case-insensitive)
    // → just those, in the given order, duplicates ignored. Returns null when a
    // non-blank list matched nothing, so the caller can surface what's available.
    private static List<Integer> selectColumns(
        String columnsCsv,
        List<String> detailColumns,
        Map<String, Reports.DetailColumn> colInfo
    ) {
        List<Integer> selected = new List<Integer>();
        if (String.isBlank(columnsCsv)) {
            for (Integer i = 0; i < detailColumns.size(); i++) {
                selected.add(i);
            }
            return selected;
        }

        Map<String, Integer> byApi = new Map<String, Integer>();
        Map<String, Integer> byLabel = new Map<String, Integer>();
        for (Integer i = 0; i < detailColumns.size(); i++) {
            byApi.put(detailColumns[i].toLowerCase(), i);
            Reports.DetailColumn dc = colInfo.get(detailColumns[i]);
            if (dc != null && dc.getLabel() != null) {
                byLabel.put(dc.getLabel().trim().toLowerCase(), i);
            }
        }

        for (String tokenRaw : columnsCsv.split(',')) {
            String key = tokenRaw.trim().toLowerCase();
            if (String.isBlank(key)) {
                continue;
            }
            Integer idx = byApi.containsKey(key) ? byApi.get(key) : byLabel.get(key);
            if (idx != null && !selected.contains(idx)) {
                selected.add(idx);
            }
        }
        return selected.isEmpty() ? null : selected;
    }

    // Builds a Hebrew error listing the report's available column labels so an
    // admin can copy the exact names into the "columns" field.
    private static String buildColumnHelp(
        List<String> detailColumns,
        Map<String, Reports.DetailColumn> colInfo
    ) {
        List<String> opts = new List<String>();
        for (String api : detailColumns) {
            Reports.DetailColumn dc = colInfo.get(api);
            opts.add(dc != null && dc.getLabel() != null ? dc.getLabel() : api);
        }
        return 'אף אחת מהעמודות שצוינו לא נמצאה בדוח. עמודות זמינות: ' +
               String.join(opts, ' | ');
    }

    // Returns the cell's value as a Salesforce record Id when it holds one
    // (record-name and lookup cells carry the Id as their value, separate from
    // the displayed label), otherwise ''. Lets the component link such cells to
    // the record they represent.
    private static String cellRecordId(Reports.ReportDataCell cell) {
        if (cell == null || cell.getValue() == null) {
            return '';
        }
        String v = String.valueOf(cell.getValue());
        if (v.length() == 15 || v.length() == 18) {
            try {
                return String.valueOf((Id) v);
            } catch (Exception e) {
                // Not an Id (just a 15/18-char string); treat as plain text.
            }
        }
        return '';
    }

    // Translates a report column's data type into the lightning-datatable cell
    // type that renders it as a clickable link. Unmapped types fall back to
    // 'text'. (URL/email/phone cells use the cell value as the link target.)
    private static String dataTypeToCellType(Reports.ColumnDataType dataType) {
        if (dataType == Reports.ColumnDataType.EMAIL_DATA) {
            return 'email';
        }
        if (dataType == Reports.ColumnDataType.URL_DATA) {
            return 'url';
        }
        if (dataType == Reports.ColumnDataType.PHONE_DATA) {
            return 'phone';
        }
        return 'text';
    }

    // Accepts a report Id directly, otherwise treats the input as a
    // DeveloperName (optionally prefixed with a managed-package namespace).
    private static Id resolveReportId(String identifier) {
        if (identifier.length() >= 15 && identifier.startsWith('00O')) {
            try {
                return (Id) identifier;
            } catch (Exception e) {
                // Not a valid Id after all; fall through to name lookup.
            }
        }

        String devName = identifier;
        String ns = null;
        if (identifier.contains('__')) {
            Integer firstSep = identifier.indexOf('__');
            ns = identifier.substring(0, firstSep);
            devName = identifier.substring(firstSep + 2);
        }

        List<Report> reports = (ns == null)
            ? [SELECT Id FROM Report WHERE DeveloperName = :devName ORDER BY NamespacePrefix NULLS LAST LIMIT 1]
            : [SELECT Id FROM Report WHERE DeveloperName = :devName AND NamespacePrefix = :ns LIMIT 1];

        return reports.isEmpty() ? null : reports[0].Id;
    }

    public class TableResult {
        @AuraEnabled public Id           reportId;
        @AuraEnabled public String       reportName;
        @AuraEnabled public List<String> columns = new List<String>();
        @AuraEnabled public List<String> columnTypes = new List<String>();
        @AuraEnabled public List<List<String>> rows = new List<List<String>>();
        @AuraEnabled public List<List<String>> links = new List<List<String>>();
        @AuraEnabled public Integer      totalRows = 0;
        @AuraEnabled public String       error;
    }
}