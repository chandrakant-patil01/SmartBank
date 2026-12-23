import { LightningElement, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getQueue from '@salesforce/apex/StaffApprovalController.getQueue';
import decide from '@salesforce/apex/StaffApprovalController.decide';
import { notify } from 'c/smartBankUtils';

export default class SmartBankApprovalQueue extends NavigationMixin(LightningElement) {
    @track items = [];
    _error;
    get error() {
        return this._error;
    }
    set error(value) {
        this._error = value;
        if (value) {
            notify(this, 'Something went wrong', value, 'error');
        }
    }
    _info;
    get info() {
        return this._info;
    }
    set info(value) {
        this._info = value;
        if (value) {
            notify(this, 'Done', value, 'success');
        }
    }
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
    rejectId;
    rejectNote = '';
    get rejecting() { return !!this.rejectId; }
    handleReject(event) { this.rejectId = event.target.dataset.id; this.rejectNote = ''; }
    handleNote(event) { this.rejectNote = event.detail.value; }
    cancelReject() { this.rejectId = undefined; }
    async confirmReject() {
        if (!this.rejectNote || !this.rejectNote.trim()) {
            this.error = 'Enter a reason.';
            return;
        }
        const id = this.rejectId;
        this.rejectId = undefined;
        await this.act(id, 'reject', this.rejectNote.trim());
    }

    handleOpen(event) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: event.target.dataset.id, actionName: 'view' }
        });
    }

    async act(recordId, action, note) {
        this.isBusy = true;
        this.error = undefined;
        this.info = undefined;
        try {
            this.info = await decide({ recordId, action, note: note || null });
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
