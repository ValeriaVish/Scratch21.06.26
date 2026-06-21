// @ts-ignore
import { getPathPrefix, getToken } from 'lightning/configProvider';
import { appConfig } from 'c/appConfig';

const { supportsSvg, isIframeInEdge } = appConfig;

const tokenNameMap = Object.assign(Object.create(null), {
    action: 'lightning.actionSprite',
    custom: 'lightning.customSprite',
    doctype: 'lightning.doctypeSprite',
    standard: 'lightning.standardSprite',
    utility: 'lightning.utilitySprite'
});

const tokenNameMapRtl = Object.assign(Object.create(null), {
    action: 'lightning.actionSpriteRtl',
    custom: 'lightning.customSpriteRtl',
    doctype: 'lightning.doctypeSpriteRtl',
    standard: 'lightning.standardSpriteRtl',
    utility: 'lightning.utilitySpriteRtl'
});

const defaultTokenValueMap = Object.assign(Object.create(null), {
    'lightning.actionSprite': '/assets/icons/action-sprite/svg/symbols.svg',
    'lightning.actionSpriteRtl': '/assets/icons/action-sprite/svg/symbols.svg',
    'lightning.customSprite': '/assets/icons/custom-sprite/svg/symbols.svg',
    'lightning.customSpriteRtl': '/assets/icons/custom-sprite/svg/symbols.svg',
    'lightning.doctypeSprite': '/assets/icons/doctype-sprite/svg/symbols.svg',
    'lightning.doctypeSpriteRtl':
        '/assets/icons/doctype-sprite/svg/symbols.svg',
    'lightning.standardSprite': '/assets/icons/standard-sprite/svg/symbols.svg',
    'lightning.standardSpriteRtl':
        '/assets/icons/standard-sprite/svg/symbols.svg',
    'lightning.utilitySprite': '/assets/icons/utility-sprite/svg/symbols.svg',
    'lightning.utilitySpriteRtl': '/assets/icons/utility-sprite/svg/symbols.svg'
});

const validNameRe = /^([a-zA-Z]+):([a-zA-Z]\w*)$/;
const underscoreRe = /_/g;

const svgTagName = /svg/i;

const spritesContainerId = 'slds-svg-sprites';

class IconService {
    spritesEl = null;
    pathPrefix = getPathPrefix();
    requestCache = {};
    symbolEls = {};
    svgFragments = {};

    /**
     *
     * @param {number} index
     */
    getMatchAtIndex(index) {
        /**
         * @param {string} iconName
         */
        const fn = (iconName) => {
            const result = validNameRe.exec(iconName);
            return result ? result[index] : '';
        };
        return fn;
    }

    getCategory = this.getMatchAtIndex(1);
    getName = this.getMatchAtIndex(2);

    /**
     *
     * @param {string} iconName
     */
    isValidName(iconName) {
        return validNameRe.test(iconName);
    }

    /**
     *
     * @param {string} iconName
     * @param {string} direction
     */
    getIconPath(iconName, direction = 'ltr') {
        if (this.isValidName(iconName)) {
            const baseIconPath = this.getBaseIconPath(
                this.getCategory(iconName),
                direction
            );
            if (baseIconPath) {
                if (isIframeInEdge) {
                    const origin = `${window.location.protocol}//${window.location.host}`;
                    return `${origin}${this.pathPrefix}${baseIconPath}#${this.getName(
                        iconName
                    )}`;
                }
                return `${this.pathPrefix}${baseIconPath}#${this.getName(iconName)}`;
            }
        }
        return '';
    }

    /**
     *
     * @param {string} iconName
     */
    computeSldsClass(iconName) {
        if (this.isValidName(iconName)) {
            const category = this.getCategory(iconName);
            const name = this.getName(iconName).replace(underscoreRe, '-');
            return `slds-icon-${category}-${name}`;
        }
        return '';
    }

    /**
     *
     * @param {HTMLElement} el
     */
    isSvgElement(el) {
        return el && svgTagName.test(el.nodeName);
    }

    /**
     *
     * @param {string} category
     * @param {*} nameMap
     */
    getDefaultBaseIconPath(category, nameMap) {
        return defaultTokenValueMap[nameMap[category]];
    }

    /**
     *
     * @param {string} category
     * @param {string} direction
     */
    getBaseIconPath(category, direction) {
        const nameMap = direction === 'rtl' ? tokenNameMapRtl : tokenNameMap;
        return (
            getToken(nameMap[category]) ||
            this.getDefaultBaseIconPath(category, nameMap)
        );
    }

    /**
     *
     * @param {string} url
     */
    fetchSvg(url) {
        return new Promise((resolve, reject) => {
            const xhr = new XMLHttpRequest();
            xhr.open('GET', url);
            xhr.onreadystatechange = () => {
                if (xhr.readyState === 4) {
                    if (xhr.status === 200) {
                        resolve(xhr.responseText);
                    } else {
                        reject(xhr);
                    }
                }
            };

            xhr.send();
        });
    }

    /**
     *
     * @param {*} el
     */
    polyfill(el) {
        if (!supportsSvg && this.isSvgElement(el)) {
            if (!this.spritesEl) {
                const spritesEl = /**@type {any}*/ (
                    document.createElement('svg')
                );
                spritesEl.xmlns = 'http://www.w3.org/2000/svg';
                spritesEl['xmlns:xlink'] = 'http://www.w3.org/1999/xlink';
                spritesEl.style.display = 'none';
                spritesEl.id = spritesContainerId;
                this.spritesEl = spritesEl;
                document.body.insertBefore(
                    spritesEl,
                    document.body.childNodes[0]
                );
            }

            Array.from(el.getElementsByTagName('use')).forEach((use) => {
                const src =
                    use.getAttribute('xlink:href') || use.getAttribute('href');

                if (src) {
                    const parts = src.split('#');
                    const url = parts[0];
                    const id = parts[1];
                    const namespace = url.replace(/[^\w]/g, '-');
                    const href = `#${namespace}-${id}`;

                    if (url.length) {
                        if (use.getAttribute('xlink:href')) {
                            use.setAttribute('xlink:href', href);
                        } else {
                            use.setAttribute('href', href);
                        }

                        if (!this.requestCache[url]) {
                            this.requestCache[url] = this.fetchSvg(url);
                        }

                        this.requestCache[url].then((svgContent) => {
                            if (!this.svgFragments[url]) {
                                const svgFragment = document
                                    .createRange()
                                    .createContextualFragment(svgContent);

                                this.svgFragments[url] = svgFragment;
                            }
                            if (!this.symbolEls[href]) {
                                const svgFragment = this.svgFragments[url];
                                const symbolEl = svgFragment.querySelector(
                                    `#${id}`
                                );

                                this.symbolEls[href] = true;
                                symbolEl.id = `${namespace}-${id}`;
                                this.spritesEl.appendChild(symbolEl);
                            }
                        });
                    }
                }
            });
        }
    }
}

export const iconService = new IconService();