import { LightningElement } from 'lwc';
import getMyBillPayments from '@salesforce/apex/BillPaymentController.getMyBillPayments';
import payBill from '@salesforce/apex/BillPaymentController.payBill';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import { reduceError, newKey, accountOptions } from 'c/smartBankUtils';
import { notify } from 'c/smartBankUtils';

const CATEGORIES = ['Electricity', 'Water', 'Gas', 'Mobile', 'Internet', 'DTH'].map((c) => ({ label: c, value: c }));

export default class SmartBankBillPay extends LightningElement {
    bills = [];
    accounts = [];
    categoryOptions = CATEGORIES;
    category = 'Electricity';
    accountId;
    billerName = '';
    consumerReference = '';
    amount;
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

    async load() {
        try {
            const [bills, accounts] = await Promise.all([getMyBillPayments(), getMyAccounts()]);
            this.bills = bills;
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
    }

    async handlePay() {
        const inputs = [...this.template.querySelectorAll('lightning-input, lightning-combobox')];
        if (!inputs.reduce((ok, el) => { el.reportValidity(); return ok && el.checkValidity(); }, true)) {
            return;
        }
        this.error = undefined;
        this.info = undefined;
        this.isBusy = true;
        try {
            const bill = await payBill({
                accountId: this.accountId, category: this.category, billerName: this.billerName,
                consumerReference: this.consumerReference, amount: Number(this.amount), requestKey: this.requestKey
            });
            this.requestKey = newKey();
            this.info = 'Bill paid (simulation). Receipt ' + bill.name + ' · ' + bill.status;
            this.amount = undefined;
            await this.load();
        } catch (e) {
            this.error = reduceError(e);
        } finally {
            this.isBusy = false;
        }
    }
}
