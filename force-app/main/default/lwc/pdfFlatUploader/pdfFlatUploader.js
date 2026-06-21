import { LightningElement, api, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import PDFLIB from '@salesforce/resourceUrl/pdflib';
import PDFJSLIB from '@salesforce/resourceUrl/pdfjslib';
import uploadFlattenedPdf from '@salesforce/apex/PdfFlatUploaderController.uploadFlattenedPdf';

export default class PdfFlatUploader extends LightningElement {
    @api recordId;
    @api label = 'העלאת PDF';

    @track isLoading = false;
    @track statusMessage = '';

    _libsReady = false;

    connectedCallback() {
        // pdfjslib already sets up GlobalWorkerOptions.workerSrc internally (combined build)
        Promise.all([loadScript(this, PDFLIB), loadScript(this, PDFJSLIB)])
            .then(() => {
                this._libsReady = true;
            })
            .catch((err) => {
                this._showToast(
                    'שגיאה',
                    'טעינת ספריות PDF נכשלה: ' + err.message,
                    'error'
                );
            });
    }

    async handleFileChange(event) {
        const file = event.target.files[0];
        if (!file) return;
        if (file.type !== 'application/pdf') {
            this._showToast('שגיאה', 'יש לבחור קובץ PDF בלבד', 'error');
            return;
        }
        if (!this._libsReady) {
            this._showToast('שגיאה', 'הספריות עדיין נטענות, נסה שוב', 'error');
            return;
        }

        this.isLoading = true;
        this.statusMessage = 'מרנדר את הקובץ...';

        try {
            const arrayBuffer = await file.arrayBuffer();
            const flatBytes = await this._renderToImagePdf(arrayBuffer);
            const base64 = this._toBase64(flatBytes);

            this.statusMessage = 'מעלה לסיילספורס...';
            await uploadFlattenedPdf({
                recordId: this.recordId,
                fileName: file.name,
                base64Data: base64
            });

            this._showToast('הצלחה', 'הקובץ הועלה בהצלחה', 'success');
            this.statusMessage = '';
            event.target.value = '';
        } catch (err) {
            const msg =
                err?.body?.message || err?.message || JSON.stringify(err);
            this._showToast('שגיאה בעיבוד', msg, 'error');
            this.statusMessage = '';
        } finally {
            this.isLoading = false;
        }
    }

    async _renderToImagePdf(arrayBuffer) {
        // eslint-disable-next-line no-undef
        const { PDFDocument } = PDFLib;
        // eslint-disable-next-line no-undef
        const pdfJs = pdfjsLib;

        const loadingTask = pdfJs.getDocument({
            data: new Uint8Array(arrayBuffer)
        });
        const srcPdf = await Promise.race([
            loadingTask.promise,
            new Promise((_, reject) =>
                // eslint-disable-next-line @lwc/lwc/no-async-operation
                setTimeout(
                    () =>
                        reject(
                            new Error('PDF.js timeout — לא נטען תוך 30 שניות')
                        ),
                    30000
                )
            )
        ]);

        const outDoc = await PDFDocument.create();

        for (let pageNum = 1; pageNum <= srcPdf.numPages; pageNum++) {
            // Pages must render sequentially: each frame reuses the same canvas
            // and the output PDF is assembled in page order.
            // eslint-disable-next-line no-await-in-loop
            const page = await srcPdf.getPage(pageNum);
            const viewport = page.getViewport({ scale: 2.0 });

            const canvas = document.createElement('canvas');
            canvas.width = viewport.width;
            canvas.height = viewport.height;

            // eslint-disable-next-line no-await-in-loop
            await page.render({
                canvasContext: canvas.getContext('2d'),
                viewport
            }).promise;

            const jpegDataUrl = canvas.toDataURL('image/jpeg', 0.92);
            const jpegBase64 = jpegDataUrl.split(',')[1];
            const jpegBytes = Uint8Array.from(atob(jpegBase64), (c) =>
                c.charCodeAt(0)
            );

            // eslint-disable-next-line no-await-in-loop
            const img = await outDoc.embedJpg(jpegBytes);
            const pageWidthPt = viewport.width / 2;
            const pageHeightPt = viewport.height / 2;
            const outPage = outDoc.addPage([pageWidthPt, pageHeightPt]);
            outPage.drawImage(img, {
                x: 0,
                y: 0,
                width: pageWidthPt,
                height: pageHeightPt
            });
        }

        return outDoc.save();
    }

    _toBase64(uint8Array) {
        let binary = '';
        const chunkSize = 8192;
        for (let i = 0; i < uint8Array.length; i += chunkSize) {
            binary += String.fromCharCode(
                ...uint8Array.subarray(i, i + chunkSize)
            );
        }
        return btoa(binary);
    }

    _showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}