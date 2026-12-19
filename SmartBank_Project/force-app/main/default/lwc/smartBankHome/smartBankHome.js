import { LightningElement } from 'lwc';

export default class SmartBankHome extends LightningElement {
    handleTransferComplete() {
        const dashboard = this.template.querySelector('c-smart-bank-dashboard');
        if (dashboard) {
            dashboard.refresh();
        }
    }
}
