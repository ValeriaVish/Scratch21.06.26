import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getReportTable from '@salesforce/apex/ReportTableController.getReportTable';

export default class ReportTable extends NavigationMixin(LightningElement) {
    // Configured in Lightning App Builder. Leave the title blank to show the report name.
    @api cardTitle;
    @api reportId; // report API Name (DeveloperName) chosen from the picklist
    @api rowLimit = 50;
    @api linkLabel = 'הצג דוח';
    // Comma-separated columns to show (by label or API name), in display order.
    // Blank shows every column in the report's own order.
    @api columnList;

    columns = [];
    rows = [];
    resolvedReportId;
    reportName;
    totalRows = 0;
    error;
    loaded = false;
    refreshedAt;

    // Load imperatively (the Apex method is not cacheable) so the report runs
    // fresh on every page load rather than serving a cached value.
    connectedCallback() {
        this.load();
    }

    async load() {
        this.loaded = false;
        this.error = undefined;
        try {
            const data = await getReportTable({
                reportIdentifier: this.reportId,
                rowLimit: this.rowLimit,
                columnsCsv: this.columnList
            });
            this.resolvedReportId = data.reportId;
            this.reportName = data.reportName;
            this.error = data.error;
            this.totalRows = data.totalRows;
            const types = data.columnTypes || [];
            const links = data.links || [];
            // A column links to the record when every row's cell in it carries a
            // record Id (record-name and lookup columns). Such a column renders
            // the label as a link to the record's page.
            const recordCol = (data.columns || []).map(
                (_, i) => links.length > 0 && links.every((r) => r && r[i])
            );
            this.columns = (data.columns || []).map((label, i) => {
                const col = { label, fieldName: `c${i}`, wrapText: true };
                if (recordCol[i]) {
                    // The cell value (c{i}_url) is the link target; the label
                    // field (c{i}) supplies the displayed text.
                    col.type = 'url';
                    col.fieldName = `c${i}_url`;
                    col.typeAttributes = { label: { fieldName: `c${i}` }, target: '_blank' };
                    return col;
                }
                // Email/url/phone field columns render as clickable links; the
                // cell value is used as the link target. Everything else stays
                // plain text.
                const type = types[i];
                if (type === 'email' || type === 'phone') {
                    col.type = type;
                } else if (type === 'url') {
                    col.type = 'url';
                    col.typeAttributes = { label: { fieldName: `c${i}` }, target: '_blank' };
                }
                return col;
            });
            this.rows = (data.rows || []).map((cells, idx) => {
                const row = { key: String(idx) };
                const ids = links[idx] || [];
                cells.forEach((cell, i) => {
                    row[`c${i}`] = cell;
                    if (recordCol[i] && ids[i]) {
                        row[`c${i}_url`] = `/${ids[i]}`;
                    }
                });
                return row;
            });
        } catch (e) {
            this.error = (e && e.body && e.body.message) || 'שגיאה בטעינת הטבלה';
        } finally {
            this.loaded = true;
            this.refreshedAt = new Date();
        }
    }

    handleRefresh() {
        return this.load();
    }

    // "As of" status shown next to the refresh control (e.g. "החל ב-היום ב-11:59"),
    // mirroring the standard report-chart card footer.
    get refreshedLabel() {
        if (!this.refreshedAt) {
            return '';
        }
        const d = this.refreshedAt;
        const time = d.toLocaleTimeString('he-IL', {
            hour: '2-digit',
            minute: '2-digit'
        });
        const dayLabel =
            d.toDateString() === new Date().toDateString()
                ? 'היום'
                : d.toLocaleDateString('he-IL');
        return `החל ב-${dayLabel} ב-${time}`;
    }

    // Defaults to the selected report's name; a configured title overrides it.
    get displayTitle() {
        if (this.cardTitle && this.cardTitle.trim()) {
            return this.cardTitle;
        }
        return this.reportName || '';
    }

    get hasError() {
        return !!this.error;
    }

    get hasRows() {
        return this.loaded && !this.error && this.rows.length > 0;
    }

    get isEmpty() {
        return this.loaded && !this.error && this.rows.length === 0;
    }

    get isLoading() {
        return !this.loaded;
    }

    get canNavigate() {
        return !!this.resolvedReportId && !this.error;
    }

    handleOpenReport() {
        if (!this.resolvedReportId) {
            return;
        }
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.resolvedReportId,
                objectApiName: 'Report',
                actionName: 'view'
            }
        });
    }
}