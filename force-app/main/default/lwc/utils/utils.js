//@ts-check
export { ClassSet } from './ClassSet';
export { EventEmitter } from './EventEmitter';
export { domUtils } from './domUtils';

class Utils {
    /**
     *
     * @param {*} cmp
     * @param {string} attrName
     * @param {*} value
     */
    attribute(cmp, attrName, value) {
        var prefix = 'v.';
        var valueName =
            attrName.indexOf(prefix) === 0 ? attrName : `${prefix}${attrName}`;
        if (value === undefined) {
            return cmp.get(valueName);
        }
        cmp.set(valueName, value);
        return undefined;
    }
    /**
     *
     * @param {*} data
     * @returns {any}
     */
    unproxyData(data) {
        if (data === undefined) {
            return data;
        }
        return JSON.parse(JSON.stringify(data));
    }
    /**
     *
     * @param {Function} func
     * @param {number} wait
     * @param {boolean} immediate
     * @returns {Function}
     */
    debounce(func, wait, immediate) {
        var timeout;

        return function executedFunction() {
            var context = this;
            var args = arguments;

            var later = function () {
                timeout = null;
                if (!immediate) func.apply(context, args);
            };

            var callNow = immediate && !timeout;

            clearTimeout(timeout);

            // eslint-disable-next-line @lwc/lwc/no-async-operation
            timeout = setTimeout(later, wait);

            if (callNow) func.apply(context, args);
        };
    }
    /**
     *
     * @param {Date} date
     * @returns {String}
     */
    formatDateForDateInput(date) {
        if (!(date instanceof Date)) {
            return '';
        }
        return `${date.getFullYear()}-${date.getMonth() + 1}-${date.getDate()}`;
    }
    /**
     *
     * @param {any[]} data
     * @param {string} key
     * @returns {Object}
     */
    buildMapFromArray(data, key) {
        if (!Array.isArray(data)) {
            return {};
        }
        return data.reduce((acc, item) => {
            acc[item[key]] = item;
            return acc;
        }, {});
    }
    /**
     *
     * @param {Array<string|number>} values
     * @returns {any[]}
     */
    buildOptionsFromValues(values = []) {
        return values.map((val) => {
            return { label: val, value: val };
        });
    }
    /**
     *
     * @param {string} url
     * @param {Object} [options]
     * @param {string} [options.fileName]
     * @param {string} [options.target]
     */
    downloadFileFromUrl(url, options = {}) {
        const { fileName = 'file', target = '_self' } = options;
        const linkEl = document.createElement('a');

        linkEl.style.display = 'none';
        linkEl.href = url;
        linkEl.download = fileName;
        linkEl.target = target;
        document.body.appendChild(linkEl);
        linkEl.click();
        document.body.removeChild(linkEl);
    }
    /**
     *
     * @param {string} template
     * @param {any[]} data
     * @returns {string}
     */
    formatTemplateText(template = '', data = []) {
        const formattedText = data.reduce((acc, dataText, index) => {
            const regexp = new RegExp(`\\{${index}\\}`, 'g');
            return acc.replace(regexp, dataText);
        }, template);
        return formattedText;
    }
    /**
     *
     * @param {string} template
     * @param {Object} data
     * @returns {string}
     */
    formatTemplateTextWithNamedParams(template = '', data = {}) {
        const formattedText = Object.keys(data).reduce((acc, key) => {
            const regexp = new RegExp(`\\{${key}\\}`, 'g');
            return acc.replace(regexp, data[key]);
        }, template);
        return formattedText;
    }
    /**
     *
     * @param {string} term
     * @returns {string}
     */
    normalizeSearchTerm(term) {
        return term.trim().replace(/\*/g, '').toLowerCase();
    }
    /**
     *
     * @param {string} text
     */
    normalizeRichText(text) {
        var result = text
            .replace(/<br\/?>/gi, '')
            .replace(/style="[^"]*"/gi, '')
            .replace(/<\/?span[^>]*?>/gi, '')
            .replace(/<h\d[^>]*?>(.*)?<\/h\d>/gi, '<p><b>$1</b></p>')
            .replace(/<\/?img[^>]*?>/gi, '')
            .replace(/<table[^>]*?>.*?<\/table>/gi, '')
            .replace(/<a[^>]*href="(?!(\/\/|https?)).*?".*?>.*?<\/a>/gi, '');
        return result;
    }
    /**
     *
     * @param {number} [interval]
     * @returns {Promise}
     */
    timeout(interval) {
        return new Promise((resolve) => {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            setTimeout(resolve, interval);
        });
    }
    /**
     * @return {Promise}
     */
    animationFrame() {
        return new Promise((resolve) => {
            // eslint-disable-next-line @lwc/lwc/no-async-operation
            window.requestAnimationFrame(resolve);
        });
    }

    /**
     *
     * @param {string} fieldName
     * @param {string} separator
     * @returns {string[]}
     */
    buildFieldNamePath(fieldName = '', separator = '.') {
        return fieldName.split(separator);
    }
    /**
     *
     * @param {Object} obj
     * @param {string|string[]} path
     * @returns {any}
     */
    getPropByFieldPath(obj = {}, path = []) {
        if (typeof path === 'string') {
            path = this.buildFieldNamePath(path);
        }
        let fieldValue;
        try {
            fieldValue = path.reduce((val, pathItem) => {
                return val[pathItem];
            }, obj);
        } catch (err) {
            console.log(err);
        }
        return fieldValue;
    }
    /**
     *
     * @param {Function} fn
     * @param {number} [retryTimeout]
     * @param {number} [maxRetries]
     * @returns {Promise}
     */
    promiseRetry(fn, retryTimeout = 100, maxRetries = 10) {
        let tryCounter = 0;

        const fnWrapper = () => {
            return Promise.resolve()
                .then(() => fn(tryCounter))
                .catch((err) => {
                    err = err || new Error('retryFn failed');
                    if (tryCounter < maxRetries) {
                        console.log('retryFn failed. trying again', err);
                        tryCounter += 1;
                        return this.timeout(retryTimeout).then(() =>
                            fnWrapper()
                        );
                    }
                    throw err;
                });
        };
        return fnWrapper();
    }
    /**
     *
     * @param {Promise[]} promisesArray
     * @returns {Promise}
     */
    buildSequencePromises(promisesArray) {
        return promisesArray.reduce((acc, promise) => {
            return acc.then(() => promise);
        }, Promise.resolve());
    }

    /**
     *
     * @param {*} val
     */
    parseJsonString(val) {
        return typeof val === 'string' ? JSON.parse(val) : val;
    }

    /**
     * Formats a value for display, automatically rounding numbers to 2 decimal places.
     * @param {*} val
     * @returns {*}
     */
    formatValue(val) {
        if (val === undefined || val === null || val === '') {
            return '-';
        }
        if (typeof val === 'number') {
            return Math.round(val * 100) / 100;
        }
        if (typeof val === 'string' && val.trim() !== '' && !isNaN(val)) {
            return Math.round(Number(val) * 100) / 100;
        }
        return val;
    }
}

export const utils = new Utils();