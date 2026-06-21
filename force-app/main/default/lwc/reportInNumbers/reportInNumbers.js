import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getReportMetric from '@salesforce/apex/HomeReportMetricController.getReportMetric';

// Named color tokens (chosen in App Builder) mapped to SLDS-aligned hex values.
const COLOR_HEX = {
    red: '#ea001e',
    orange: '#fe9339',
    green: '#2e844a',
    blue: '#0176d3',
    gray: '#747474'
};

export default class ReportInNumbers extends NavigationMixin(LightningElement) {
    // Configured in Lightning App Builder. Leave blank to show the report name.
    @api cardTitle;
    @api reportId; // report API Name (DeveloperName) chosen from the picklist
    @api aggregateName = 'RowCount';
    @api valueColor = '#c23934';
    @api linkLabel = 'הצג דוח';

    // "מספר מקוצר" (shortened) renders 1.2K / 3.4M; "full" keeps the report's formatting.
    @api displayUnits = 'full';

    // Dashboard-style ranges: color the number (and a range bar) by where the
    // value falls relative to the two breakpoints.
    @api showRange = false;
    @api breakpoint1;
    @api breakpoint2;
    @api rangeColorLow = 'red';
    @api rangeColorMid = 'orange';
    @api rangeColorHigh = 'green';

    value; // report-formatted label
    rawValue; // raw numeric value (may be null)
    resolvedReportId;
    reportName;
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
            const data = await getReportMetric({
                reportIdentifier: this.reportId,
                aggregateName: this.aggregateName
            });
            this.value = data.value;
            this.rawValue = data.rawValue;
            this.resolvedReportId = data.reportId;
            this.reportName = data.reportName;
            this.error = data.error;
        } catch (e) {
            this.error = (e && e.body && e.body.message) || 'שגיאה בטעינת המדד';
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

    get showValue() {
        return this.loaded && !this.error;
    }

    get isLoading() {
        return !this.loaded;
    }

    get canNavigate() {
        return !!this.resolvedReportId && !this.error;
    }

    // The number shown big. "Shortened" compacts the raw value; otherwise the
    // report's own formatted label (which keeps currency / percent symbols) wins.
    get displayValue() {
        if (this.displayUnits === 'shortened' && this.rawValue != null) {
            return new Intl.NumberFormat('en', {
                notation: 'compact',
                maximumFractionDigits: 1
            }).format(Number(this.rawValue));
        }
        return this.value;
    }

    // null when ranges are off / value isn't numeric / breakpoints unusable.
    get rangeColor() {
        if (!this.showRange || this.rawValue == null) {
            return null;
        }
        const v = Number(this.rawValue);
        const b1 = Number(this.breakpoint1);
        const b2 = Number(this.breakpoint2);
        if (Number.isFinite(b1) && v < b1) {
            return COLOR_HEX[this.rangeColorLow] || this.rangeColorLow;
        }
        if (Number.isFinite(b2) && v < b2) {
            return COLOR_HEX[this.rangeColorMid] || this.rangeColorMid;
        }
        if (Number.isFinite(b1) || Number.isFinite(b2)) {
            return COLOR_HEX[this.rangeColorHigh] || this.rangeColorHigh;
        }
        return null;
    }

    get valueStyle() {
        // A matched range color wins; otherwise the configured single color.
        return `color: ${this.rangeColor || this.valueColor};`;
    }

    // A thin three-segment bar (low / mid / high) with a pointer at the current
    // value — echoes the dashboard metric's range display.
    get showRangeBar() {
        return (
            this.showRange &&
            this.rawValue != null &&
            Number.isFinite(Number(this.breakpoint1)) &&
            Number.isFinite(Number(this.breakpoint2))
        );
    }

    get rangeSegments() {
        const v = Number(this.rawValue);
        const b1 = Number(this.breakpoint1);
        const b2 = Number(this.breakpoint2);
        // Give the top (high) segment headroom so it stays visible below b2.
        const max = Math.max(b2 * 1.25, v, b1 + 1);
        const pct = (n) => `${Math.max(0, Math.min(100, (n / max) * 100))}%`;
        const colorOf = (token) => COLOR_HEX[token] || token;
        return [
            { key: 'low', style: `width:${pct(b1)};background:${colorOf(this.rangeColorLow)};` },
            { key: 'mid', style: `width:${pct(b2 - b1)};background:${colorOf(this.rangeColorMid)};` },
            { key: 'high', style: `flex:1;background:${colorOf(this.rangeColorHigh)};` }
        ];
    }

    get markerStyle() {
        const v = Number(this.rawValue);
        const b1 = Number(this.breakpoint1);
        const b2 = Number(this.breakpoint2);
        const max = Math.max(b2 * 1.25, v, b1 + 1);
        const left = Math.max(0, Math.min(100, (v / max) * 100));
        return `right:${left}%;`; // RTL: position from the right edge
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