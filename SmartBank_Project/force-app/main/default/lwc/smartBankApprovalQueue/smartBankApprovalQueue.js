import { LightningElement, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getQueue from '@salesforce/apex/StaffApprovalController.getQueue';
import decide from '@salesforce/apex/StaffApprovalController.decide';

export default class SmartBankApprovalQueue extends NavigationMixin(LightningElement) {
    @track items = [];
    error;
    info;
    isBusy = false;

    connectedCallback() {
        this.load();
    }

    get hasItems() { return this.items.length > 0; }
    get rows() {
        return this.items.map((i) => ({
            ...i,
            noQuick: !i.canQuickDecide,
            typeClass: 'sb-chip ' + (i.requestType === 'Loan' ? 'sb-chip-amber' : i.requestType === 'Account application' ? 'sb-chip-rose' : 'sb-chip-green')
        }));
    }

    async load() {
        this.isBusy = true;
        this.error = undefined;
        try {
            this.items = await getQueue();
        } catch (e) {
            this.error = this.msg(e);
        } finally {
            this.isBusy = false;
        }
    }

    handleRefresh() { this.info = undefined; this.load(); }
    handleApprove(event) { this.act(event.target.dataset.id, 'approve'); }
    handleReject(event) { this.act(event.target.dataset.id, 'reject'); }

    handleOpen(event) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: event.target.dataset.id, actionName: 'view' }
        });
    }

    async act(recordId, action) {
        this.isBusy = true;
        this.error = undefined;
        this.info = undefined;
        try {
            this.info = await decide({ recordId, action, note: null });
            this.items = await getQueue();
        } catch (e) {
            this.error = this.msg(e);
        } finally {
            this.isBusy = false;
        }
    }

    msg(e) {
        return (e && e.body && e.body.message) || (e && e.message) || 'Unexpected error';
    }
}
