import { LightningElement } from 'lwc';
import getMyLoans from '@salesforce/apex/LoanController.getMyLoans';
import previewEmi from '@salesforce/apex/LoanController.previewEmi';
import applyForLoan from '@salesforce/apex/LoanController.applyForLoan';
import getSchedule from '@salesforce/apex/LoanController.getSchedule';
import repayEmi from '@salesforce/apex/LoanController.repayEmi';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import { reduceError, accountOptions } from 'c/smartBankUtils';
import { notify, validateForm } from 'c/smartBankUtils';

const TYPES = ['Personal', 'Home', 'Education', 'Vehicle'].map((t) => ({ label: t, value: t }));
const SCHEDULE_COLUMNS = [
    { label: '#', fieldName: 'installmentNo', initialWidth: 50 },
    { label: 'Due date', fieldName: 'dueDate', type: 'date-local' },
    { label: 'EMI', fieldName: 'emi', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Interest', fieldName: 'interestPart', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Principal', fieldName: 'principalPart', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Balance', fieldName: 'closingBalance', type: 'currency', typeAttributes: { currencyCode: 'INR' } }
];

export default class SmartBankLoans extends LightningElement {
    loans = [];
    accounts = [];
    typeOptions = TYPES;
    scheduleColumns = SCHEDULE_COLUMNS;
    schedule = [];
    scheduleLoanId;
    accountId;
    loanType = 'Personal';
    principal;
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

    connectedCallback() {
        this.load();
    }

    get options() { return accountOptions(this.accounts); }
    get hasSchedule() { return this.schedule.length > 0; }

    async load() {
        try {
            const [loans, accounts] = await Promise.all([getMyLoans(), getMyAccounts()]);
            this.loans = loans;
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

    async run(fn, message) {
        this.error = undefined;
        this.info = undefined;
        this.isBusy = true;
        try {
            const result = await fn();
            this.info = message;
            await this.load();
            return result;
        } catch (e) {
            this.error = reduceError(e);
            return undefined;
        } finally {
            this.isBusy = false;
        }
    }

    async handlePreview() {
        this.error = undefined;
        if (!validateForm(this.template)) {
            return;
        }
        try {
            this.quote = await previewEmi({ loanType: this.loanType, principal: Number(this.principal), months: Number(this.months) });
        } catch (e) {
            this.error = reduceError(e);
        }
    }

    async handleApply() {
        if (!validateForm(this.template)) {
            return undefined;
        }
        const ok = await this.run(
            async () => { await applyForLoan({ accountId: this.accountId, loanType: this.loanType, principal: Number(this.principal), months: Number(this.months) }); return true; },
            'Loan application submitted (simulation). A branch employee will review it.'
        );
        if (ok === true) {
            this.loanType = 'Personal';
            this.principal = undefined;
            this.months = 12;
            this.quote = undefined;
        }
        return ok;
    }

    scrollToSchedule = false;

    renderedCallback() {
        if (this.scrollToSchedule) {
            const anchor = this.template.querySelector('.sb-schedule-anchor');
            if (anchor) {
                this.scrollToSchedule = false;
                anchor.scrollIntoView({ behavior: 'smooth', block: 'start' });
            }
        }
    }

    async handleSchedule(event) {
        const id = event.target.dataset.id;
        this.error = undefined;
        try {
            this.schedule = (await getSchedule({ loanId: id })).map((r) => ({ ...r, key: r.installmentNo }));
            this.scheduleLoanId = id;
            this.scrollToSchedule = true;
        } catch (e) {
            this.error = reduceError(e);
        }
    }

    async handleRepay(event) {
        const id = event.target.dataset.id;
        const receipt = await this.run(() => repayEmi({ loanId: id }), 'EMI paid.');
        if (receipt) {
            this.info = 'EMI paid. Reference ' + receipt.reference;
        }
    }
}
