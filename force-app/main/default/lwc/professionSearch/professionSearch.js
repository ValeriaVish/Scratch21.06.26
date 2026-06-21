import { LightningElement, api, track } from 'lwc';
import professionDataUrl from '@salesforce/resourceUrl/professionID_by_ProducerID';

export default class ProfessionSearch extends LightningElement {
    // Public properties
    @api required = false;
    @api isHebrew = false;
    @api label;
    @api disabled = false;

    _producerId;
    @api
    get producerId() {
        return this._producerId;
    }
    set producerId(value) {
        this._producerId = value;
        if (value) {
            this.loadProfessionsForProducer();
        }
    }

    _value;
    @api
    get value() {
        return this._value;
    }
    set value(val) {
        this._value = val;
        if (val && this.allProfessionsForProducer.length > 0) {
            this.setInitialSelection(val);
        }
    }

    // Internal state
    @track searchTerm = '';
    @track isDropdownOpen = false;
    @track filteredProfessions = [];
    @track selectedProfessionDescription = '';
    @track allProfessionsData = null; // Cache for entire JSON
    @track allProfessionsForProducer = []; // Professions for current producer
    @track focusedIndex = -1;
    @track dropdownStyle = ''; // Dynamic positioning for fixed dropdown
    @track displayLimit = 50; // Start with 50, increase with "Load More"

    // Lifecycle
    async connectedCallback() {
        await this.loadStaticResource();
        if (this._producerId) {
            this.loadProfessionsForProducer();
        }
    }

    // Computed properties
    get computedLabel() {
        return this.label || (this.isHebrew ? 'מקצוע' : 'Profession');
    }

    get placeholder() {
        return this.isHebrew ? 'חפש מקצוע...' : 'Search profession...';
    }

    get dropdownClass() {
        return `slds-dropdown ${this.isDropdownOpen ? 'slds-is-open' : ''}`;
    }

    get hasResults() {
        return this.filteredProfessions.length > 0;
    }

    get noResultsMessage() {
        return this.isHebrew ? 'לא נמצאו תוצאות' : 'No results found';
    }

    get inputValue() {
        return this.selectedProfessionDescription || this.searchTerm;
    }

    get hasMoreResults() {
        // Check if there are more results beyond what's currently displayed
        const totalAvailable =
            this.searchTerm.trim() === ''
                ? this.allProfessionsForProducer.length
                : this.allProfessionsForProducer.filter((p) =>
                      p.professionDescription
                          .toLowerCase()
                          .includes(this.searchTerm.toLowerCase())
                  ).length;
        return totalAvailable > this.filteredProfessions.length;
    }

    get resultsCountMessage() {
        const totalAvailable =
            this.searchTerm.trim() === ''
                ? this.allProfessionsForProducer.length
                : this.allProfessionsForProducer.filter((p) =>
                      p.professionDescription
                          .toLowerCase()
                          .includes(this.searchTerm.toLowerCase())
                  ).length;
        const showing = this.filteredProfessions.length;

        return this.isHebrew
            ? `מציג ${showing} מתוך ${totalAvailable} תוצאות`
            : `Showing ${showing} of ${totalAvailable} results`;
    }

    get loadMoreLabel() {
        return this.isHebrew ? 'טען עוד 50' : 'Load 50 More';
    }

    // Data loading
    async loadStaticResource() {
        try {
            const response = await fetch(professionDataUrl);
            if (!response.ok) {
                throw new Error(
                    `Failed to load profession data: ${response.statusText}`
                );
            }
            this.allProfessionsData = await response.json();
        } catch (error) {
            console.error('Error loading profession data:', error);
            this.allProfessionsData = {};
        }
    }

    loadProfessionsForProducer() {
        if (!this.allProfessionsData || !this._producerId) {
            return;
        }

        const producerKey = String(this._producerId);
        this.allProfessionsForProducer =
            this.allProfessionsData[producerKey] || [];

        // Clear selection when producer changes
        this.selectedProfessionDescription = '';
        this.searchTerm = '';
        this._value = null;

        // Reset filtered list
        this.filteredProfessions = [];

        // If there was a pre-selected value, set it now
        if (this._value) {
            this.setInitialSelection(this._value);
        }
    }

    setInitialSelection(professionId) {
        const profession = this.allProfessionsForProducer.find(
            (p) => p.professionId === professionId
        );
        if (profession) {
            this.selectedProfessionDescription =
                profession.professionDescription;
            this._value = profession.professionId;
        }
    }

    // Calculate dropdown position for fixed positioning
    calculateDropdownPosition() {
        const inputElement = this.template.querySelector(
            '.slds-combobox__input'
        );
        if (!inputElement) return;

        const rect = inputElement.getBoundingClientRect();
        if (!rect || rect.width === 0) return;

        const dropdownMaxHeight = 300;
        const viewportHeight = window.innerHeight;

        // Check if there's enough space below
        const spaceBelow = viewportHeight - rect.bottom;
        const showAbove = spaceBelow < 150 && rect.top > dropdownMaxHeight;

        // Ensure minimum width
        const width = Math.max(rect.width, 200);

        if (showAbove) {
            // Position above the input
            const maxH = Math.min(dropdownMaxHeight, rect.top - 10);
            this.dropdownStyle = `position: fixed; bottom: ${viewportHeight - rect.top + 2}px; left: ${rect.left}px; width: ${width}px; max-height: ${maxH}px;`;
        } else {
            // Position below the input
            const maxH = Math.min(
                dropdownMaxHeight,
                Math.max(spaceBelow - 10, 150)
            );
            this.dropdownStyle = `position: fixed; top: ${rect.bottom + 2}px; left: ${rect.left}px; width: ${width}px; max-height: ${maxH}px;`;
        }
    }

    // Event handlers
    handleInsideClick() {
        // Flag that the click occurred inside the component
        this._clickWasInside = true;
    }

    handleLoadMore() {
        // Increase display limit by 50
        this.displayLimit += 50;

        // Reload filtered professions with new limit
        if (this.searchTerm.trim() === '') {
            this.filteredProfessions = this.getLimitedResults(
                this.allProfessionsForProducer
            );
        } else {
            const searchLower = this.searchTerm.toLowerCase();
            const filtered = this.allProfessionsForProducer.filter(
                (profession) =>
                    profession.professionDescription
                        .toLowerCase()
                        .includes(searchLower)
            );
            this.filteredProfessions = this.getLimitedResults(filtered);
        }
        this.updateFocusedClasses();
    }

    handleInputFocus() {
        if (this.disabled) return;

        // Reset display limit when opening dropdown
        this.displayLimit = 50;

        // Show all professions on focus
        this.filteredProfessions = this.getLimitedResults(
            this.allProfessionsForProducer
        );
        this.isDropdownOpen = true;
        this.focusedIndex = -1;

        // Calculate dropdown position (defer to ensure DOM is ready)
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        requestAnimationFrame(() => {
            this.calculateDropdownPosition();
        });
    }

    handleInputChange(event) {
        if (this.disabled) return;

        // Reset display limit when searching
        this.displayLimit = 50;

        this.searchTerm = event.target.value;
        this.selectedProfessionDescription = '';
        this._value = null;

        if (this.searchTerm.trim() === '') {
            // Show all professions if search is empty
            this.filteredProfessions = this.getLimitedResults(
                this.allProfessionsForProducer
            );
        } else {
            // Filter professions based on search term
            const searchLower = this.searchTerm.toLowerCase();
            const filtered = this.allProfessionsForProducer.filter(
                (profession) =>
                    profession.professionDescription
                        .toLowerCase()
                        .includes(searchLower)
            );
            this.filteredProfessions = this.getLimitedResults(filtered);
        }

        this.isDropdownOpen = true;
        this.focusedIndex = -1;
        this.updateFocusedClasses();
    }

    handleProfessionSelect(event) {
        const professionId = parseInt(event.currentTarget.dataset.id, 10);
        const profession = this.allProfessionsForProducer.find(
            (p) => p.professionId === professionId
        );

        if (profession) {
            this.selectedProfessionDescription =
                profession.professionDescription;
            this.searchTerm = '';
            this._value = profession.professionId;
            this.isDropdownOpen = false;
            this.focusedIndex = -1;

            // Dispatch event to parent
            this.dispatchEvent(
                new CustomEvent('professionselected', {
                    detail: {
                        producerId: this._producerId,
                        professionId: profession.professionId,
                        professionDescription: profession.professionDescription
                    }
                })
            );
        }
    }

    handleInputKeyDown(event) {
        if (this.disabled) return;

        if (!this.isDropdownOpen) {
            if (event.key === 'ArrowDown') {
                this.handleInputFocus();
                event.preventDefault();
            }
            return;
        }

        switch (event.key) {
            case 'ArrowDown':
                event.preventDefault();
                this.focusedIndex = Math.min(
                    this.focusedIndex + 1,
                    this.filteredProfessions.length - 1
                );
                this.updateFocusedClasses();
                this.scrollToFocusedItem();
                break;
            case 'ArrowUp':
                event.preventDefault();
                this.focusedIndex = Math.max(this.focusedIndex - 1, 0);
                this.updateFocusedClasses();
                this.scrollToFocusedItem();
                break;
            case 'Enter':
                event.preventDefault();
                if (
                    this.focusedIndex >= 0 &&
                    this.focusedIndex < this.filteredProfessions.length
                ) {
                    const profession =
                        this.filteredProfessions[this.focusedIndex];
                    this.handleProfessionSelect({
                        currentTarget: {
                            dataset: { id: profession.professionId }
                        }
                    });
                }
                break;
            case 'Escape':
                event.preventDefault();
                this.closeDropdown();
                break;
            default:
                break;
        }
    }

    handleClickOutside(event) {
        // If the click was inside the component (caught by handleInsideClick), ignore it
        if (this._clickWasInside) {
            this._clickWasInside = false;
            return;
        }

        // Also check if the click target is the host element itself (fallback)
        const hostElement = this.template.host;
        if (hostElement && hostElement.contains(event.target)) {
            return;
        }

        // Also check the fixed-position dropdown which may be visually outside
        // but still part of this component's DOM (fallback for direct checks)
        const dropdown = this.template.querySelector('.slds-dropdown');
        if (dropdown) {
            const dropdownRect = dropdown.getBoundingClientRect();
            if (
                event.clientX >= dropdownRect.left &&
                event.clientX <= dropdownRect.right &&
                event.clientY >= dropdownRect.top &&
                event.clientY <= dropdownRect.bottom
            ) {
                return; // Click was on the dropdown
            }
        }

        this.closeDropdown();
    }

    closeDropdown() {
        this.isDropdownOpen = false;
        this.focusedIndex = -1;

        // If no selection was made, clear the search term
        if (!this.selectedProfessionDescription) {
            this.searchTerm = '';
        }
    }

    scrollToFocusedItem() {
        // Use setTimeout to ensure DOM has updated
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => {
            const listbox = this.template.querySelector('[role="listbox"]');
            const items = this.template.querySelectorAll('[role="option"]');

            if (listbox && items && items[this.focusedIndex]) {
                const focusedItem = items[this.focusedIndex];
                const listboxRect = listbox.getBoundingClientRect();
                const itemRect = focusedItem.getBoundingClientRect();

                if (itemRect.bottom > listboxRect.bottom) {
                    focusedItem.scrollIntoView({ block: 'nearest' });
                } else if (itemRect.top < listboxRect.top) {
                    focusedItem.scrollIntoView({ block: 'nearest' });
                }
            }
        }, 0);
    }

    getOptionClass(index) {
        const baseClass =
            'slds-media slds-listbox__option slds-listbox__option_entity slds-listbox__option_has-meta';
        return index === this.focusedIndex
            ? `${baseClass} slds-has-focus`
            : baseClass;
    }

    updateFocusedClasses() {
        // Update the CSS class for each profession based on focused index
        this.filteredProfessions = this.filteredProfessions.map(
            (profession, index) => ({
                ...profession,
                optionClass: this.getOptionClass(index)
            })
        );
    }

    // Helper methods
    getLimitedResults(professions) {
        // Limit results based on displayLimit for performance
        const limited = professions
            .slice(0, this.displayLimit)
            .map((profession, index) => ({
                ...profession,
                key: `profession_${profession.professionId}`,
                optionClass: this.getOptionClass(index)
            }));
        return limited;
    }

    // Public methods
    @api
    validate() {
        if (this.required && !this._value) {
            return {
                isValid: false,
                errorMessage: this.isHebrew
                    ? 'נא לבחור מקצוע'
                    : 'Please select a profession'
            };
        }
        return { isValid: true };
    }

    @api
    clear() {
        this.selectedProfessionDescription = '';
        this.searchTerm = '';
        this._value = null;
        this.filteredProfessions = [];
        this.isDropdownOpen = false;
        this.focusedIndex = -1;
    }

    renderedCallback() {
        // Add click outside listener
        if (this.isDropdownOpen && !this._clickOutsideListener) {
            this._clickOutsideListener = this.handleClickOutside.bind(this);
            this._scrollListener = this.handleScroll.bind(this);
            this._resizeListener = this.handleResize.bind(this);
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(() => {
                document.addEventListener('click', this._clickOutsideListener);
                window.addEventListener('scroll', this._scrollListener, true);
                window.addEventListener('resize', this._resizeListener);
            }, 0);
        } else if (!this.isDropdownOpen && this._clickOutsideListener) {
            document.removeEventListener('click', this._clickOutsideListener);
            window.removeEventListener('scroll', this._scrollListener, true);
            window.removeEventListener('resize', this._resizeListener);
            this._clickOutsideListener = null;
            this._scrollListener = null;
            this._resizeListener = null;
        }
    }

    handleScroll() {
        if (this.isDropdownOpen) {
            this.calculateDropdownPosition();
        }
    }

    handleResize() {
        if (this.isDropdownOpen) {
            this.calculateDropdownPosition();
        }
    }

    disconnectedCallback() {
        // Clean up event listeners
        if (this._clickOutsideListener) {
            document.removeEventListener('click', this._clickOutsideListener);
            this._clickOutsideListener = null;
        }
        if (this._scrollListener) {
            window.removeEventListener('scroll', this._scrollListener, true);
            this._scrollListener = null;
        }
        if (this._resizeListener) {
            window.removeEventListener('resize', this._resizeListener);
            this._resizeListener = null;
        }
    }
}