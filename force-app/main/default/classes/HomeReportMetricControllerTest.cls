// SeeAllData=true is required because Reports cannot be created in tests and
// Reports.ReportManager.runReport must execute against a real report.
@isTest(SeeAllData=true)
private class HomeReportMetricControllerTest {

    private static Report anyReport() {
        List<Report> rs = [SELECT Id, DeveloperName FROM Report LIMIT 1];
        return rs.isEmpty() ? null : rs[0];
    }

    @isTest
    static void blankIdentifierReturnsError() {
        HomeReportMetricController.MetricResult res =
            HomeReportMetricController.getReportMetric('', 'RowCount');
        System.assertNotEquals(null, res.error, 'Blank identifier should produce an error');
        System.assertEquals(null, res.reportId, 'No report should be resolved');
    }

    @isTest
    static void unknownReportReturnsError() {
        HomeReportMetricController.MetricResult res =
            HomeReportMetricController.getReportMetric('NoSuchReport_zzz_unlikely', 'RowCount');
        System.assertNotEquals(null, res.error, 'Unknown report should produce an error');
    }

    @isTest
    static void runsReportByIdAndDevName() {
        Report r = anyReport();
        // Org without any reports: nothing to run, the error paths above suffice.
        if (r == null) {
            return;
        }

        Test.startTest();
        HomeReportMetricController.MetricResult byId =
            HomeReportMetricController.getReportMetric(r.Id, 'RowCount');
        HomeReportMetricController.MetricResult byName =
            HomeReportMetricController.getReportMetric(r.DeveloperName, null);
        Test.stopTest();

        System.assertEquals(r.Id, byId.reportId, 'Should resolve a raw Id');
        System.assertEquals(r.Id, byName.reportId, 'Should resolve a DeveloperName to the Id');
        System.assertEquals(null, byId.error, 'Running a real report should not error');
    }

    @isTest
    static void unknownAggregateListsAvailableOnes() {
        Report r = anyReport();
        if (r == null) {
            return; // Org without reports: error paths above suffice.
        }

        Test.startTest();
        HomeReportMetricController.MetricResult res =
            HomeReportMetricController.getReportMetric(r.Id, 's!NoSuchField_zzz');
        Test.stopTest();

        System.assertNotEquals(null, res.error, 'A bogus aggregate should produce an error');
        System.assert(
            res.error.contains('RowCount'),
            'The error should list the available aggregates, including RowCount'
        );
    }

    @isTest
    static void aggregateLabelResolvesToValue() {
        Report r = anyReport();
        if (r == null) {
            return; // Org without reports: error paths above suffice.
        }

        // Discover a real aggregate label from a report that exposes one, then
        // confirm the controller accepts that label (not just the API name).
        Reports.ReportResults results = Reports.ReportManager.runReport(r.Id, false);
        Map<String, Reports.AggregateColumn> info =
            results.getReportExtendedMetadata().getAggregateColumnInfo();
        String label;
        if (info != null) {
            for (String key : info.keySet()) {
                Reports.AggregateColumn col = info.get(key);
                if (col != null && String.isNotBlank(col.getLabel())) {
                    label = col.getLabel();
                    break;
                }
            }
        }
        if (label == null) {
            return; // This report has no labeled aggregate to exercise.
        }

        Test.startTest();
        HomeReportMetricController.MetricResult res =
            HomeReportMetricController.getReportMetric(r.Id, label);
        Test.stopTest();

        System.assertEquals(null, res.error,
            'A valid aggregate label should resolve, not error: ' + res.error);
    }

    @isTest
    static void displayUnitsPicklistReturnsValues() {
        ReportDisplayUnitsPicklist pl = new ReportDisplayUnitsPicklist();
        System.assertNotEquals(null, pl.getDefaultValue(), 'A default value is expected');
        VisualEditor.DynamicPickListRows rows = pl.getValues();
        System.assertNotEquals(null, rows, 'Display-unit rows should be returned');
    }

    @isTest
    static void rangeColorPicklistReturnsValues() {
        ReportRangeColorPicklist pl = new ReportRangeColorPicklist();
        System.assertEquals(null, pl.getDefaultValue(), 'No default value expected');
        VisualEditor.DynamicPickListRows rows = pl.getValues();
        System.assertNotEquals(null, rows, 'Range-color rows should be returned');
    }

    @isTest
    static void picklistReturnsReports() {
        ReportInNumbersPicklist pl = new ReportInNumbersPicklist();
        System.assertEquals(null, pl.getDefaultValue(), 'No default value expected');

        VisualEditor.DynamicPickListRows rows = pl.getValues();
        System.assertNotEquals(null, rows, 'Picklist rows should be returned');
        // Org has reports, so the catalog dropdown should be non-empty.
        if (anyReport() != null) {
            System.assert(rows.size() > 0, 'Picklist should list available reports');
        }
    }
}