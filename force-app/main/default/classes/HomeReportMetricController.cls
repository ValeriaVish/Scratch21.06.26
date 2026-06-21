public with sharing class HomeReportMetricController {

    /**
     * Runs a report synchronously and returns a single aggregate value
     * (the report's grand total) plus its Id/name, so a Home/App page LWC can
     * render a dashboard-style metric number with a link to the full report.
     *
     * @param reportIdentifier  a 15/18-char report Id, OR a report
     *                          DeveloperName (with or without a managed-package
     *                          namespace prefix, e.g. 'ProFin__My_Report').
     * @param aggregateName     which aggregate to display. Defaults to
     *                          'RowCount' (record count). For a summary field
     *                          use the API aggregate name, e.g. 's!Amount'.
     *
     * Not cacheable: the component calls this imperatively on every page load
     * (and on manual refresh) so the metric always reflects current data.
     */
    @AuraEnabled
    public static MetricResult getReportMetric(String reportIdentifier, String aggregateName) {
        MetricResult res = new MetricResult();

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
            Reports.ReportResults results = Reports.ReportManager.runReport(reportId, false);
            res.reportName = results.getReportMetadata().getName();

            List<String> aggNames = results.getReportMetadata().getAggregates();
            // With includeDetails=false the grand-total fact is a
            // ReportFactWithSummaries; getAggregates() lives on the base class.
            Reports.ReportFact grand = (Reports.ReportFact) results.getFactMap().get('T!T');
            List<Reports.SummaryValue> aggs = grand.getAggregates();

            // Locate the requested aggregate; RowCount is always the final one.
            //
            // NOTE (easy to forget): a report aggregate for a field reached
            // through a lookup is named with the *object API name* of the
            // related object, e.g. 's!ProFin__Offer__c.ProFin__Expected_premium__c'.
            // Admins naturally write the *relationship name* instead
            // ('ProFin__Offer__r.…'), so we accept that and normalize '__r.' to
            // '__c.' before matching. The '.' anchors the swap to the
            // relationship segment, never to a field name (fields end in '__c').
            String target = String.isBlank(aggregateName) ? 'RowCount' : aggregateName.trim();
            target = target.replace('__r.', '__c.');
            // Admins may type the aggregate's *display label* (the name they
            // gave a summary/row-level formula in the report builder, e.g.
            // 'התקבל אישור הפקדה') instead of its cryptic API name ('FORMULA1').
            // Resolve a label to its API name before matching, so either works.
            target = resolveAggregateApiName(target, aggNames, results);
            Integer idx = -1;
            for (Integer i = 0; i < aggNames.size(); i++) {
                if (aggNames[i] == target) { idx = i; break; }
            }
            if (idx == -1 || idx >= aggs.size()) {
                // An explicitly requested aggregate that the report doesn't
                // expose: don't silently fall back — tell the admin exactly
                // which aggregate API names this report offers, so the
                // free-text "צבירה" field becomes self-documenting.
                if (target != 'RowCount') {
                    res.error = buildAggregateHelp(target, results);
                    return res;
                }
                idx = aggs.size() - 1;
            }

            Reports.SummaryValue sv = aggs[idx];
            res.value = sv.getLabel();
            // Raw numeric value too, so the component can re-format it
            // (e.g. shortened units) and color it by range.
            Object raw = sv.getValue();
            if (raw != null) {
                try {
                    res.rawValue = Decimal.valueOf(String.valueOf(raw));
                } catch (Exception ignore) {
                    // Non-numeric aggregate: keep the label, leave rawValue null.
                }
            }
        } catch (Exception e) {
            res.error = e.getMessage();
        }
        return res;
    }

    // Resolves the value an admin typed in the "מדד" field to an aggregate API
    // name. If it's already a valid API name (or RowCount) it's returned as-is;
    // otherwise it's matched, case-insensitively, against the aggregates'
    // display labels via the extended metadata, so the formula's friendly name
    // works just as well as 'FORMULA1' / 's!CDF1'. Unmatched input is returned
    // unchanged, letting the caller surface the "available aggregates" help.
    private static String resolveAggregateApiName(
        String target,
        List<String> aggNames,
        Reports.ReportResults results
    ) {
        if (target == 'RowCount' || aggNames.contains(target)) {
            return target;
        }
        Map<String, Reports.AggregateColumn> info =
            results.getReportExtendedMetadata().getAggregateColumnInfo();
        if (info == null) {
            return target;
        }
        String targetLower = target.toLowerCase();
        // Pass 1: exact label match wins, so it always beats the fuzzier
        // suffix match below (e.g. 'התקבל אישור הפקדה' → FORMULA1, never s!CDF1).
        for (String key : info.keySet()) {
            Reports.AggregateColumn col = info.get(key);
            if (col != null && col.getLabel() != null
                    && col.getLabel().trim().toLowerCase() == targetLower) {
                return key;
            }
        }
        // Pass 2: a summarized column (e.g. the SUM of a row-level formula)
        // carries a localized grand-total suffix appended to its label —
        // 'התקבל אישור הפקדה?' becomes 'התקבל אישור הפקדה? כולל' ('… Total' in
        // English). An admin copying just the column name won't include it, so
        // also accept a label that is the typed name + a space + suffix —
        // but only when exactly one column matches, to avoid guessing.
        String prefix = targetLower + ' ';
        String match = null;
        Boolean ambiguous = false;
        for (String key : info.keySet()) {
            Reports.AggregateColumn col = info.get(key);
            if (col != null && col.getLabel() != null
                    && col.getLabel().trim().toLowerCase().startsWith(prefix)) {
                if (match == null) { match = key; } else { ambiguous = true; }
            }
        }
        return (match != null && !ambiguous) ? match : target;
    }

    // Builds a Hebrew error listing the report's available aggregates (label +
    // API name) so an admin can copy the exact value into the "צבירה" field.
    private static String buildAggregateHelp(String requested, Reports.ReportResults results) {
        List<String> opts = new List<String>{ 'ספירת רשומות = RowCount' };
        Map<String, Reports.AggregateColumn> info =
            results.getReportExtendedMetadata().getAggregateColumnInfo();
        if (info != null) {
            for (String key : info.keySet()) {
                Reports.AggregateColumn col = info.get(key);
                String label = (col != null && col.getLabel() != null) ? col.getLabel() : key;
                // Show the relationship form ('__r.') we want admins to use; the
                // matcher normalizes it back to '__c.' when the value is entered.
                opts.add(label + ' = ' + key.replace('__c.', '__r.'));
            }
        }
        return 'המדד שהוזן (' + requested + ') לא קיים בדוח. ' +
               'ערכים אפשריים: ' + String.join(opts, ' | ');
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

    public class MetricResult {
        @AuraEnabled public Id      reportId;
        @AuraEnabled public String  reportName;
        @AuraEnabled public String  value;     // report-formatted label
        @AuraEnabled public Decimal rawValue;  // raw numeric value (null if non-numeric)
        @AuraEnabled public String  error;
    }
}