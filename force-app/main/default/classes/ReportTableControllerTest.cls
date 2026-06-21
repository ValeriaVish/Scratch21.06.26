// SeeAllData=true is required because Reports cannot be created in tests and
// Reports.ReportManager.runReport must execute against a real report.
@isTest(SeeAllData=true)
private class ReportTableControllerTest {

    private static Report anyReport() {
        List<Report> rs = [SELECT Id, DeveloperName FROM Report LIMIT 1];
        return rs.isEmpty() ? null : rs[0];
    }

    @isTest
    static void blankIdentifierReturnsError() {
        ReportTableController.TableResult res =
            ReportTableController.getReportTable('', 50, null);
        System.assertNotEquals(null, res.error, 'Blank identifier should produce an error');
        System.assertEquals(null, res.reportId, 'No report should be resolved');
    }

    @isTest
    static void unknownReportReturnsError() {
        ReportTableController.TableResult res =
            ReportTableController.getReportTable('NoSuchReport_zzz_unlikely', 50, null);
        System.assertNotEquals(null, res.error, 'Unknown report should produce an error');
    }

    @isTest
    static void runsReportByIdAndDevName() {
        Report r = anyReport();
        if (r == null) {
            return; // Org without reports: error paths above suffice.
        }

        Test.startTest();
        ReportTableController.TableResult byId =
            ReportTableController.getReportTable(r.Id, 5, null);
        ReportTableController.TableResult byName =
            ReportTableController.getReportTable(r.DeveloperName, null, null);
        Test.stopTest();

        System.assertEquals(r.Id, byId.reportId, 'Should resolve a raw Id');
        System.assertEquals(r.Id, byName.reportId, 'Should resolve a DeveloperName to the Id');
        System.assertEquals(null, byId.error, 'Running a real report should not error');
        System.assert(byId.rows.size() <= 5, 'Row limit should be honored');
    }

    @isTest
    static void columnSelectionFiltersAndReportsUnknown() {
        Report r = anyReport();
        if (r == null) {
            return; // Org without reports: error paths above suffice.
        }

        Test.startTest();
        ReportTableController.TableResult all =
            ReportTableController.getReportTable(r.Id, 5, null);
        ReportTableController.TableResult bogus =
            ReportTableController.getReportTable(r.Id, 5, 'זזז_NoSuchColumn');
        // Selecting a real column (by its label) should narrow to just that one.
        ReportTableController.TableResult one =
            (all.error == null && !all.columns.isEmpty())
                ? ReportTableController.getReportTable(r.Id, 5, all.columns[0])
                : null;
        Test.stopTest();

        System.assertNotEquals(null, bogus.error, 'A bogus column should produce an error');
        if (one != null) {
            System.assertEquals(null, one.error, 'Selecting a real column should not error');
            System.assertEquals(1, one.columns.size(), 'Only the selected column should remain');
        }
    }

    @isTest
    static void namespacedUnknownReportReturnsError() {
        // Exercises the namespace-prefixed resolution branch.
        ReportTableController.TableResult res =
            ReportTableController.getReportTable('ProFin__NoSuchReport_zzz', 50, null);
        System.assertNotEquals(null, res.error, 'Unknown namespaced report should produce an error');
        System.assertEquals(null, res.reportId, 'No report should be resolved');
    }

    @isTest
    static void picklistReturnsReports() {
        ReportCatalogPicklist pl = new ReportCatalogPicklist();
        System.assertEquals(null, pl.getDefaultValue(), 'No default value expected');

        VisualEditor.DynamicPickListRows rows = pl.getValues();
        System.assertNotEquals(null, rows, 'Picklist rows should be returned');
        if (anyReport() != null) {
            System.assert(rows.size() > 0, 'Picklist should list available reports');
        }
    }
}