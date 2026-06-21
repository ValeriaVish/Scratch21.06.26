import { LightningElement, api } from 'lwc';
import { PENSION_FUND_DATA } from 'c/pensionCalculatorForm';
import { PROVIDENT_FUND_DATA } from 'c/providentFundCalculatorForm';
import { EDUCATION_FUND_DATA } from 'c/educationFundCalculatorForm';

export default class PratCalculatorPolicyCompareView extends LightningElement {
    @api compareRows = [];
    @api isHebrew = false;

    // Investment route data — safe defaults for Risk policies
    @api newMixPlans = [];
    @api existedMixPlans = [];
    @api newInvestmentPathId = 0;
    @api existedInvestmentPathId = 0;
    @api kerenNo = '';
    @api detectedPolicyType = '';

    get columnHeaders() {
        return {
            field: this.isHebrew ? 'שם שדה' : 'Field Name',
            oldValue: this.isHebrew ? 'פוליסה ישנה' : 'Old Policy',
            newValue: this.isHebrew ? 'פוליסה חדשה' : 'New Policy'
        };
    }

    get modalTitle() {
        return this.isHebrew ? 'השוואת שינויים' : 'Changes Comparison';
    }

    get confirmLabel() {
        return this.isHebrew ? 'אשר' : 'Confirm';
    }

    get cancelLabel() {
        return this.isHebrew ? 'ביטול' : 'Cancel';
    }

    /**
     * Combines the flat field rows (passed from parent) with investment route rows
     * built internally from the pension-specific mix plan props.
     * For Risk policies all investment props are empty/zero so the section is skipped.
     */
    get allRows() {
        return [...this.compareRows, ...this.buildInvestmentRouteCompareRows()];
    }

    /**
     * Builds comparison rows for investment routes / mix plans.
     *
     * Both sides (old and new) are normalized to a mix plan array before
     * comparison so all four transition types are handled correctly:
     *   single → single, multi → multi, single → multi, multi → single.
     *
     * A single-path side (investmentPathId > 0, mixPlans empty) is
     * synthesized as a single mix plan entry at 100% so the per-route
     * loop can compare it uniformly against the other side.
     *
     * Returns [] for Risk policies (all investment props are empty/zero).
     */
    buildInvestmentRouteCompareRows() {
        const fundDataByPolicyType = {
            Pension_Fund: PENSION_FUND_DATA,
            Provident_Funds: PROVIDENT_FUND_DATA,
            Investment_Provident_Fund: PROVIDENT_FUND_DATA,
            Education_Fund: EDUCATION_FUND_DATA
        };
        const fundData = fundDataByPolicyType[this.detectedPolicyType];
        const fundRoutes =
            fundData?.[String(this.kerenNo)]?.investmentRoutes || [];

        const resolveRouteLabel = (planNumber) => {
            const track = fundRoutes.find(
                (r) => String(r.value) === String(planNumber)
            );
            return track ? track.label : String(planNumber);
        };

        // Normalize a single-path side into a mix plan array for uniform comparison.
        // When investmentPathId > 0, mixPlans is [] (API contract); synthesize one
        // entry at 100% so the per-route loop can render it against the other side.
        const normalizeSide = (mixPlans, investmentPathId) => {
            if (mixPlans?.length > 0) return mixPlans;
            if (investmentPathId > 0) {
                return [
                    {
                        PlanNumber: String(investmentPathId),
                        TypeMix: 1,
                        Percent: 1,
                        DirectExpenses: 0
                    }
                ];
            }
            return [];
        };

        const normalizedNew = normalizeSide(
            this.newMixPlans,
            this.newInvestmentPathId
        );
        const normalizedExisted = normalizeSide(
            this.existedMixPlans,
            this.existedInvestmentPathId
        );

        if (!normalizedNew.length && !normalizedExisted.length) {
            return [];
        }

        const sectionHeader = {
            key: 'investment-routes-header',
            label: this.isHebrew ? 'מסלולי השקעה' : 'Investment Routes',
            oldValue: '',
            newValue: '',
            isChanged: false,
            isSectionHeader: true,
            rowClass: 'section-header-row'
        };

        const allPlanNumbers = new Set([
            ...normalizedNew.map((m) => String(m.PlanNumber)),
            ...normalizedExisted.map((m) => String(m.PlanNumber))
        ]);

        const rows = [sectionHeader];

        for (const planNumber of allPlanNumbers) {
            const routeLabel = resolveRouteLabel(planNumber);

            const existsInOld = normalizedExisted.some(
                (m) => String(m.PlanNumber) === planNumber
            );
            const existsInNew = normalizedNew.some(
                (m) => String(m.PlanNumber) === planNumber
            );

            const oldValue = existsInOld ? routeLabel : '';
            const newValue = existsInNew ? routeLabel : '';
            const isChanged = oldValue !== newValue;

            rows.push({
                key: `inv-route-${planNumber}`,
                label: routeLabel,
                oldValue,
                newValue,
                isChanged,
                rowClass: isChanged ? 'highlight-changed-row' : ''
            });
        }

        return rows;
    }

    handleConfirm() {
        this.dispatchEvent(new CustomEvent('confirm'));
    }

    handleCancel() {
        this.dispatchEvent(new CustomEvent('cancel'));
    }
}