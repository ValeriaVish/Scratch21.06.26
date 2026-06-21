import { ShowToastEvent } from 'lightning/platformShowToastEvent';

// import Error from "@salesforce/label/c.error";
// import Success from "@salesforce/label/c.success";
// import Info from "@salesforce/label/c.info";
// import Warning from "@salesforce/label/c.warning";

const variants = {
    error: 'error',
    success: 'success',
    warning: 'warning',
    info: 'info'
};
const modes = {
    dismissable: 'dismissable',
    pester: 'pester',
    sticky: 'sticky'
};

// const labels = {
//   Error,
//   Success,
//   Info,
//   Warning
// };

class ToastService {
    // labels = labels;
    variants = variants;
    modes = modes;

    error(cmp, config) {
        this.show(
            cmp,
            Object.assign({ title: this.labels.Error }, config, {
                variant: variants.error
            })
        );
    }
    success(cmp, config) {
        console.log(this.labels.Success);
        this.show(
            cmp,
            Object.assign({ title: this.labels.Success }, config, {
                variant: variants.success
            })
        );
        console.log(config);
    }
    warning(cmp, config) {
        this.show(
            cmp,
            Object.assign({ title: this.labels.Success }, config, {
                variant: variants.warning
            })
        );
    }
    info(cmp, config) {
        this.show(
            cmp,
            Object.assign({ title: this.labels.Info }, config, {
                variant: variants.info
            })
        );
    }
    show(cmp, config) {
        const options = Object.assign(
            {
                message: 'message',
                mode: modes.dismissable
            },
            config
        );
        cmp.dispatchEvent(new ShowToastEvent(options));
    }
}

export const toastService = new ToastService();