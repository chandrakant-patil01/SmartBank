import { LightningElement } from 'lwc';

export default class SmartBankPortal extends LightningElement {
    handleTransferComplete() {
        const dashboard = this.template.querySelector('c-smart-bank-dashboard');
        if (dashboard) {
            dashboard.refresh();
        }
        const notes = this.template.querySelector('c-smart-bank-notifications');
        if (notes) {
            notes.refresh();
        }
    }
}
