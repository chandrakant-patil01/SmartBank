import { LightningElement } from 'lwc';
import getMyDeposits from '@salesforce/apex/DepositController.getMyDeposits';
import preview from '@salesforce/apex/DepositController.preview';
import openFixedDeposit from '@salesforce/apex/DepositController.openFixedDeposit';
import openRecurringDeposit from '@salesforce/apex/DepositController.openRecurringDeposit';
import payRdInstallment from '@salesforce/apex/DepositController.payRdInstallment';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import { reduceError, newKey, accountOptions } from 'c/smartBankUtils';
import { notify, validateForm } from 'c/smartBankUtils';

const KINDS = [{ label: 'Fixed deposit (FD)', value: 'FD' }, { label: 'Recurring deposit (RD)', value: 'RD' }];

export default class SmartBankDeposits extends LightningElement {
    deposits = [];
    accounts = [];
    kindOptions = KINDS;
    kind = 'FD';
    accountId;
    amount;
    months = 12;
    quote;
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
    requestKey = newKey();

    connectedCallback() {
        this.load();
    }

    get options() { return accountOptions(this.accounts); }
    get isFd() { return this.kind === 'FD'; }
    get amountLabel() { return this.isFd ? 'Deposit amount (INR)' : 'Monthly installment (INR)'; }

    async load() {
        try {
            const [deposits, accounts] = await Promise.all([getMyDeposits(), getMyAccounts()]);
            this.deposits = deposits.map((d) => ({ ...d, key: d.kind + d.id, amountLabel: d.kind === 'FD' ? 'Principal' : 'Installment' }));
            this.accounts = accounts;
            if (!this.accountId && this.options.length) {
                this.accountId = this.options[0].value;
            }
        } catch (e) {
            this.error = reduceError(e);
        }
    }

    handleChange(event) {
        const { name, value } = event.target;
        this[name] = value;
        this.quote = undefined;
    }

    async handlePreview() {
        this.error = undefined;
        if (!validateForm(this.template)) {
            return;
        }
        try {
            this.quote = await preview({ kind: this.kind, amount: Number(this.amount), months: Number(this.months) });
        } catch (e) {
            this.error = reduceError(e);
        }
    }

    async handleOpen() {
        if (!validateForm(this.template)) {
            return;
        }
        this.error = undefined;
        this.info = undefined;
        this.isBusy = true;
        try {
            if (this.isFd) {
                await openFixedDeposit({ accountId: this.accountId, principal: Number(this.amount), months: Number(this.months), requestKey: this.requestKey });
                this.requestKey = newKey();
            } else {
                await openRecurringDeposit({ accountId: this.accountId, monthly: Number(this.amount), months: Number(this.months) });
            }
            this.info = 'Deposit opened (simulation).';
            this.kind = 'FD';
            this.amount = undefined;
            this.months = 12;
            this.quote = undefined;
            await this.load();
        } catch (e) {
            this.error = reduceError(e);
        } finally {
            this.isBusy = false;
        }
    }

    async handlePay(event) {
        const id = event.target.dataset.id;
        this.error = undefined;
        this.info = undefined;
        this.isBusy = true;
        try {
            const receipt = await payRdInstallment({ depositId: id });
            this.info = 'Installment paid. Reference ' + receipt.reference;
            await this.load();
        } catch (e) {
            this.error = reduceError(e);
        } finally {
            this.isBusy = false;
        }
    }
}
