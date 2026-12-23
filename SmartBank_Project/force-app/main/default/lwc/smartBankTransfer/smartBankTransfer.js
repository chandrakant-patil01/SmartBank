import { LightningElement } from 'lwc';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import getMyBeneficiaries from '@salesforce/apex/BeneficiaryController.getMyBeneficiaries';
import submitTransferValues from '@salesforce/apex/TransactionController.submitTransferValues';
import { notify } from 'c/smartBankUtils';

const MODES = [
    { label: 'Within SmartBank (internal)', value: 'INTERNAL' },
    { label: 'NEFT (simulated)', value: 'NEFT' },
    { label: 'RTGS (simulated)', value: 'RTGS' },
    { label: 'IMPS (simulated)', value: 'IMPS' },
    { label: 'UPI (simulated)', value: 'UPI' }
];

export default class SmartBankTransfer extends LightningElement {
    modeOptions = MODES;
    accounts = [];
    beneficiaries = [];
    fromAccountId;
    mode = 'INTERNAL';
    toAccountNumber = '';
    beneficiaryId;
    amount;
    remarks = '';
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
    receipt;
    isSubmitting = false;
    requestKey = this.newKey();

    connectedCallback() {
        this.load();
    }

    get accountOptions() {
        return this.accounts
            .filter((a) => a.status === 'Active')
            .map((a) => ({ label: a.accountType + ' ' + a.maskedNumber, value: a.id }));
    }
    get beneficiaryOptions() {
        return this.beneficiaries.map((b) => ({ label: b.name + ' ' + b.maskedAccount, value: b.id }));
    }
    get isInternal() { return this.mode === 'INTERNAL'; }

    async load() {
        try {
            const [accounts, beneficiaries] = await Promise.all([getMyAccounts(), getMyBeneficiaries()]);
            this.accounts = accounts;
            this.beneficiaries = beneficiaries;
            const def = accounts.find((a) => a.isDefault && a.status === 'Active') || accounts.find((a) => a.status === 'Active');
            this.fromAccountId = def ? def.id : undefined;
        } catch (e) {
            this.error = this.reduceError(e);
        }
    }

    handleChange(event) {
        const name = event.target.name;
        const value = event.detail && event.detail.value !== undefined ? event.detail.value : event.target.value;
        if (name === 'from') this.fromAccountId = value;
        else if (name === 'mode') this.mode = value;
        else if (name === 'toAccountNumber') this.toAccountNumber = value;
        else if (name === 'beneficiary') this.beneficiaryId = value;
        else if (name === 'amount') this.amount = value;
        else if (name === 'remarks') this.remarks = value;
    }

    async handleSubmit() {
        this.error = undefined;
        this.receipt = undefined;
        const inputs = [...this.template.querySelectorAll('lightning-input, lightning-combobox')];
        const valid = inputs.reduce((ok, el) => { el.reportValidity(); return ok && el.checkValidity(); }, true);
        if (!valid) {
            return;
        }
        // Fall back to the account shown in the box if the change event was missed.
        const fromBox = this.template.querySelector('lightning-combobox[name="from"]');
        const fromId = this.fromAccountId || (fromBox && fromBox.value) || null;
        if (!fromId) {
            this.error = 'Please choose the account to transfer from.';
            return;
        }
        this.isSubmitting = true;
        try {
            // UI validation is a convenience only; the server re-validates everything.
            this.receipt = await submitTransferValues({
                fromAccountId: fromId,
                mode: this.mode,
                toAccountNumber: this.isInternal ? this.toAccountNumber : null,
                beneficiaryId: this.isInternal ? null : this.beneficiaryId,
                amount: Number(this.amount),
                remarks: this.remarks,
                idempotencyKey: this.requestKey
            });
            notify(this, 'Transfer successful', 'Reference ' + this.receipt.reference + ' · ' + this.receipt.status, 'success');
            this.requestKey = this.newKey();           // new action => new request reference
            this.amount = undefined;
            this.remarks = '';
            this.toAccountNumber = '';
            this.dispatchEvent(new CustomEvent('transfercomplete', { bubbles: true, composed: true }));
        } catch (e) {
            this.error = this.reduceError(e);           // same key is kept so a retry cannot double-post
        } finally {
            this.isSubmitting = false;
        }
    }

    newKey() {
        if (typeof crypto !== 'undefined' && crypto.randomUUID) {
            return crypto.randomUUID();
        }
        return 'k' + Date.now() + Math.random().toString(36).slice(2, 12);
    }

    reduceError(e) {
        return (e && e.body && e.body.message) || (e && e.message) || 'Unexpected error';
    }
}
