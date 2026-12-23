import { LightningElement, api } from 'lwc';

const STYLE = {
    success: { icon: 'utility:success', css: 'sbt sbt-success' },
    error: { icon: 'utility:error', css: 'sbt sbt-error' },
    warning: { icon: 'utility:warning', css: 'sbt sbt-warning' },
    info: { icon: 'utility:info', css: 'sbt sbt-info' }
};

/** In-page toast stack for the customer portal (works on any Experience Cloud site type). */
export default class SmartBankToast extends LightningElement {
    toasts = [];
    seq = 0;

    @api
    show(title, message, variant) {
        const v = STYLE[variant] ? variant : 'info';
        const id = ++this.seq;
        this.toasts = [...this.toasts, { id, title, message, icon: STYLE[v].icon, css: STYLE[v].css, role: v === 'error' ? 'alert' : 'status' }];
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => this.remove(id), v === 'error' ? 9000 : 5000);
    }

    remove(id) {
        this.toasts = this.toasts.filter((t) => t.id !== id);
    }

    handleClose(event) {
        this.remove(Number(event.currentTarget.dataset.id));
    }
}
