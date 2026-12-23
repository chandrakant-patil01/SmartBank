import { LightningElement } from 'lwc';
import getMyChequeBooks from '@salesforce/apex/ChequeController.getMyChequeBooks';
import getMyCheques from '@salesforce/apex/ChequeController.getMyCheques';
import requestChequeBook from '@salesforce/apex/ChequeController.requestChequeBook';
import stopCheque from '@salesforce/apex/ChequeController.stopCheque';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import { reduceError, accountOptions } from 'c/smartBankUtils';
import { notify, validateForm } from 'c/smartBankUtils';

const LEAVES = [10, 25, 50, 100].map((n) => ({ label: n + ' leaves', value: String(n) }));

export default class SmartBankCheques extends LightningElement {
    books = [];
    cheques = [];
    accounts = [];
    accountId;
    leaves = '25';
    leafOptions = LEAVES;
    stopId;
    stopReason = '';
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

    get options() { return accountOptions(this.accounts); }
    get stopping() { return !!this.stopId; }
    get chequeRows() { return this.cheques.map((c) => ({ ...c, key: c.id })); }

    async load() {
        try {
            const [books, cheques, accounts] = await Promise.all([getMyChequeBooks(), getMyCheques(), getMyAccounts()]);
            this.books = books;
            this.cheques = cheques;
            this.accounts = accounts;
            if (!this.accountId && this.options.length) {
                this.accountId = this.options[0].value;
            }
        } catch (e) {
            this.error = reduceError(e);
        }
    }

    handleAccount(e) { this.accountId = e.detail.value; }
    handleLeaves(e) { this.leaves = e.detail.value; }
    handleReason(e) { this.stopReason = e.detail.value; }
    startStop(e) { this.stopId = e.target.dataset.id; this.stopReason = ''; }
    cancelStop() { this.stopId = undefined; }

    async run(fn, message) {
        this.isBusy = true;
        let ok = false;
        try {
            await fn();
            ok = true;
            notify(this, 'Done', message, 'success');
        } catch (e) {
            notify(this, 'Request not processed', reduceError(e), 'error');
        } finally {
            this.isBusy = false;
        }
        if (ok) {
            try {
                await this.load();
            } catch (e) {
                notify(this, 'Could not refresh', reduceError(e), 'error');
            }
        }
        return ok;
    }

    async handleRequest() {
        if (!validateForm(this.template, '.sb-request-form lightning-combobox')) {
            return undefined;
        }
        const ok = await this.requestBook();
        if (ok) {
            this.leaves = '25';
        }
        return ok;
    }

    requestBook() {
        return this.run(() => requestChequeBook({ accountId: this.accountId, leaves: Number(this.leaves) }), 'Cheque book requested. A branch employee will issue it.');
    }

    async confirmStop() {
        if (!this.stopReason || !this.stopReason.trim()) {
            validateForm(this.template, 'lightning-textarea');
            notify(this, 'Reason required', 'Enter a reason for stopping the payment.', 'error');
            return;
        }
        const id = this.stopId;
        const ok = await this.run(() => stopCheque({ chequeId: id, reason: this.stopReason }), 'Payment stopped on the cheque.');
        if (ok) {
            this.stopId = undefined;
            this.stopReason = '';
        }
    }
}
