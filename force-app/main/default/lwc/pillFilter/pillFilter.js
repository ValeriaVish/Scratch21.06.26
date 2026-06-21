import { LightningElement, api } from 'lwc';

export default class PillFilter extends LightningElement {
    @api isHebrew = false;
    @api options;
    @api label = 'Policy filter';
    selectedFilter = 'All';

    get filters() {
        const rawOptions = this.options || [
            {
                label: this.isHebrew ? 'טרום ייעוץ' : 'Pre-consultation',
                value: 'Pre-consultation'
            },
            {
                label: this.isHebrew ? 'פרודוקציה' : 'Produkzia',
                value: 'Produkzia'
            },
            {
                label: this.isHebrew ? 'הכל' : 'All',
                value: 'All'
            }
        ];
        const allIdx = rawOptions.findIndex((o) => o.value === 'All');
        const options =
            this.isHebrew && allIdx > 0
                ? [
                      rawOptions[allIdx],
                      ...rawOptions.filter((_, i) => i !== allIdx)
                  ]
                : rawOptions;

        return options.map((opt) => ({
            ...opt,
            cssClass:
                this.selectedFilter === opt.value
                    ? 'toggle-btn selected'
                    : 'toggle-btn'
        }));
    }

    handleFilterClick(event) {
        this.selectedFilter = event.currentTarget.dataset.value;
        this.dispatchEvent(
            new CustomEvent('filterchange', {
                detail: { value: this.selectedFilter }
            })
        );
    }
}