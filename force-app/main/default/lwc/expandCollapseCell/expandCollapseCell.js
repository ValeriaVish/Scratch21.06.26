import { LightningElement, api, track } from 'lwc';

/**
 * expandCollapseCell
 *
 * Presentational component that renders a single expand/collapse text block
 * (recommendation mode) or a multi-item panel with a master chip toggle
 * (insight mode).
 *
 * Modes:
 *  - Single-item (recommendation): set `text` + `hasValue`. Renders one block.
 *  - Multi-item  (insight):        set `items` array. count > 1 → chip + panel.
 *                                  count === 1 falls through to single-item rendering.
 */
export default class ExpandCollapseCell extends LightningElement {
    // ─── @api ────────────────────────────────────────────────────────────────

    /** Single-item text (recommendation mode) */
    @api
    get text() {
        return this._text;
    }
    set text(value) {
        this._text = value;
        this._overflowChecked = false;
        this._isExpanded = false;
        this._needsToggle = false;
    }

    _text;

    /** Placeholder shown when there is no value */
    @api emptyLabel = '';

    /** Whether there is actual content to display */
    @api hasValue = false;

    /**
     * Color variant: 'recommendation' (blue) | 'insight' (green).
     * Drives CSS class names on the toggle button and chevron.
     */
    @api variant = 'recommendation';

    /** Whether the UI is in Hebrew — affects chip label text */
    @api isHebrew = false;

    /**
     * Multi-item array: [{ id, label, text }]
     * When supplied and length > 1 → chip + panel mode.
     * When length === 1 → single-item mode using items[0].text.
     */
    @api
    get items() {
        return this._items;
    }
    set items(value) {
        this._items = value;
        this._initInternalItems(value);
        // Reset panel and overflow flags when data changes
        this._isPanelOpen = false;
        this._overflowChecked = false;
    }

    // ─── Private state ───────────────────────────────────────────────────────

    _items = null;
    _overflowChecked = false;

    @track _isPanelOpen = false;
    @track _isExpanded = false; // single-item expand state
    @track _needsToggle = false; // single-item overflow flag — false until measured
    @track _internalItems = []; // multi-item internal copies with per-item state
    _hasBeenExpanded = false; // tracks if single-item was ever expanded (for animation)

    // ─── Lifecycle ───────────────────────────────────────────────────────────

    connectedCallback() {
        this._applyHostDirection();
    }

    renderedCallback() {
        this._applyHostDirection();
        if (this._overflowChecked) return;

        if (this.isSingleMode) {
            const span = this.template.querySelector(
                '.ecc-chip--single .ecc-chip-label'
            );
            if (!span || span.clientHeight === 0) return; // not rendered yet — defer
            this._overflowChecked = true;
            this._needsToggle = this._textOverflows(span);
        } else if (this._isPanelOpen) {
            // Measure the ecc-item-body spans — that's where the truncatable text lives.
            // Defer if any body span has no height yet (panel animation still in progress).
            const bodies = this.template.querySelectorAll(
                '.ecc-panel .ecc-item-body'
            );
            if (!bodies || bodies.length === 0) return;
            const allVisible = Array.from(bodies).every(
                (s) => s.clientHeight > 0
            );
            if (!allVisible) return;
            this._overflowChecked = true;
            this._internalItems = this._internalItems.map((item) => {
                const body = this.template.querySelector(
                    `.ecc-panel .ecc-chip-label[data-id="${item.id}"] .ecc-item-body`
                );
                if (!body) return item;
                const overflows = this._textOverflows(body);
                return { ...item, needsToggle: overflows };
            });
        }
    }

    // ─── Computed: mode helpers ───────────────────────────────────────────────

    get isSingleMode() {
        // Single mode when no items array, or array has exactly 1 entry
        return !this._items || this._items.length <= 1;
    }

    get isMultiMode() {
        return !this.isSingleMode;
    }

    // ─── Computed: single-item ────────────────────────────────────────────────

    get singleText() {
        if (this._items && this._items.length === 1) {
            return this._items[0].text;
        }
        return this._text;
    }

    // ─── Computed: single-item chip ───────────────────────────────────────────

    get chipSingleClass() {
        return this._isExpanded
            ? 'ecc-chip ecc-chip--single ecc-chip--open'
            : 'ecc-chip ecc-chip--single';
    }

    get singleLabelClass() {
        const base = 'ecc-chip-label slds-text-body_small';
        if (this._isExpanded) return `${base} ecc-chip-label--expanded`;
        if (this._hasBeenExpanded) return `${base} ecc-chip-label--collapsing`;
        return base;
    }

    // ─── Computed: multi-item chip ────────────────────────────────────────────

    get chipLabel() {
        const count = this._items ? this._items.length : 0;
        return this.isHebrew ? `${count} תובנות` : `${count} insights`;
    }

    get chipClass() {
        return this._isPanelOpen ? 'ecc-chip ecc-chip--open' : 'ecc-chip';
    }

    get panelClass() {
        return this._isPanelOpen ? 'ecc-panel ecc-panel--open' : 'ecc-panel';
    }

    /**
     * Tooltip shown on hover over the chip.
     * Shows each insight label + first ~200 chars of its text, separated by blank lines.
     */
    get chipTooltip() {
        if (!this._items) return '';
        return this._items
            .map((item) => {
                const preview =
                    item.text.length > 200
                        ? item.text.slice(0, 200) + '…'
                        : item.text;
                return `${item.label}:\n${preview}`;
            })
            .join('\n\n');
    }

    get singleLabelStyle() {
        return `direction:${this._textDirection(this.singleText)}`;
    }

    get internalItems() {
        return this._internalItems.map((item) => ({
            ...item,
            chipClass: this._itemChipClass(item.isExpanded),
            labelClass: this._itemLabelClass(item.isExpanded),
            bodyClass: this._itemBodyClass(
                item.isExpanded,
                item.hasBeenExpanded
            ),
            combinedText: `${item.label}:\n${item.text}`,
            bodyStyle: `direction:${this._textDirection(item.text)}`
        }));
    }

    // ─── Handlers: single-item ────────────────────────────────────────────────

    handleToggle(event) {
        event.stopPropagation();
        this._isExpanded = !this._isExpanded;
        if (this._isExpanded) {
            this._hasBeenExpanded = true;
        }
    }

    // ─── Handlers: multi-item ─────────────────────────────────────────────────

    handleChipToggle(event) {
        event.stopPropagation();
        this._isPanelOpen = !this._isPanelOpen;
        if (!this._isPanelOpen) {
            // Collapsing: reset individual item expanded states
            this._resetInternalItems();
        } else {
            // Opening: let renderedCallback re-measure overflow now that items are visible
            this._overflowChecked = false;
        }
    }

    handleItemToggle(event) {
        event.stopPropagation();
        const id = event.currentTarget.dataset.id;
        this._internalItems = this._internalItems.map((item) => {
            if (item.id !== id) return item;
            const expanded = !item.isExpanded;
            return {
                ...item,
                isExpanded: expanded,
                hasBeenExpanded: item.hasBeenExpanded || expanded
            };
        });
    }

    // ─── Private helpers ──────────────────────────────────────────────────────

    _applyHostDirection() {
        const dir = this.isHebrew ? 'rtl' : 'ltr';
        this.template.host.style.direction = dir;
    }

    _initInternalItems(items) {
        if (!items) {
            this._internalItems = [];
            return;
        }
        this._internalItems = items.map((item) => ({
            ...item,
            isExpanded: false,
            hasBeenExpanded: false,
            needsToggle: false
        }));
    }

    _resetInternalItems() {
        this._internalItems = this._internalItems.map((item) => ({
            ...item,
            isExpanded: false,
            needsToggle: false
        }));
    }

    _itemChipClass(expanded) {
        return expanded
            ? 'ecc-chip ecc-chip--single ecc-chip--open'
            : 'ecc-chip ecc-chip--single';
    }

    _itemBodyClass(expanded, hasBeenExpanded) {
        if (expanded) return 'ecc-item-body';
        return hasBeenExpanded
            ? 'ecc-item-body ecc-item-body--collapsing'
            : 'ecc-item-body';
    }

    _itemLabelClass(expanded) {
        const base = 'ecc-chip-label slds-text-body_small';
        return expanded ? `${base} ecc-chip-label--expanded` : base;
    }

    /**
     * Returns 'rtl' if the text starts with Hebrew/Arabic characters, else 'ltr'.
     */
    _textDirection(text) {
        if (!text) return 'ltr';
        const firstChar = text.trimStart()[0];
        if (!firstChar) return 'ltr';
        const code = firstChar.charCodeAt(0);
        const isRtl =
            (code >= 0x0590 && code <= 0x05ff) || // Hebrew
            (code >= 0x0600 && code <= 0x06ff); // Arabic
        return isRtl ? 'rtl' : 'ltr';
    }

    /**
     * Reliably detects whether a text span has more content than the collapsed
     * single-line view can show.
     *
     * Two cases that require a toggle button:
     *
     * 1. Text contains newlines — always needs expand to show full content,
     *    regardless of how it renders with white-space:nowrap.
     *
     * 2. Text is a single long line that is horizontally clipped — detected by
     *    temporarily setting white-space:pre-wrap + overflow:visible + max-height:none
     *    so the browser lays the text out naturally, then checking if scrollHeight
     *    exceeds the collapsed single-line clientHeight.
     *
     * If the panel is not visible yet (clientHeight === 0), return true
     * optimistically so the button is shown until a real measurement is possible.
     */
    _textOverflows(span) {
        // Case 1: explicit newlines always mean there is more content below
        const textContent = span.textContent || '';
        if (textContent.includes('\n')) return true;

        // Case 2: measure whether text wraps beyond 1 line when allowed to flow
        const savedWhiteSpace = span.style.whiteSpace;
        const savedMaxHeight = span.style.maxHeight;
        const savedOverflow = span.style.overflow;

        span.style.whiteSpace = 'pre-wrap';
        span.style.maxHeight = 'none';
        span.style.overflow = 'visible';

        const naturalHeight = span.scrollHeight;

        span.style.whiteSpace = savedWhiteSpace;
        span.style.maxHeight = savedMaxHeight;
        span.style.overflow = savedOverflow;

        const collapsedHeight = span.clientHeight;
        return naturalHeight > collapsedHeight;
    }
}