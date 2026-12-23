import { LightningElement } from 'lwc';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import getDestinationAccounts from '@salesforce/apex/SmartBankAccountController.getDestinationAccounts';
import addBeneficiary from '@salesforce/apex/BeneficiaryController.addBeneficiary';
import deactivateBeneficiary from '@salesforce/apex/BeneficiaryController.deactivateBeneficiary';
import getMyBeneficiaries from '@salesforce/apex/BeneficiaryController.getMyBeneficiaries';
import submitTransferValues from '@salesforce/apex/TransactionController.submitTransferValues';
import { notify, validateForm } from 'c/smartBankUtils';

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
    destinations = [];
    showAdd = false;
    benName = '';
    benBank = '';
    benAccount = '';
    benIfsc = '';
    get addToggleLabel() { return this.showAdd ? 'Cancel' : 'Add new beneficiary'; }
    get canRemove() { return !!this.beneficiaryId && !this.showAdd; }
    toggleAdd() { this.showAdd = !this.showAdd; }
    handleBenChange(event) {
        const f = event.target.name;
        const v = event.detail.value;
        if (f === 'benName') this.benName = v;
        else if (f === 'benBank') this.benBank = v;
        else if (f === 'benAccount') this.benAccount = v;
        else if (f === 'benIfsc') this.benIfsc = v;
    }
    async handleAddBeneficiary() {
        if (!validateForm(this.template, '.sb-ben-form lightning-input')) {
            return;
        }
        this.isSubmitting = true;
        try {
            const id = await addBeneficiary({
                name: this.benName, bankName: this.benBank, accountNumber: this.benAccount,
                ifsc: this.benIfsc, rail: this.mode
            });
            this.beneficiaries = await getMyBeneficiaries();
            this.beneficiaryId = id;
            this.benName = ''; this.benBank = ''; this.benAccount = ''; this.benIfsc = '';
            this.showAdd = false;
            notify(this, 'Beneficiary saved', 'You can now send money to this beneficiary.', 'success');
        } catch (e) {
            notify(this, 'Beneficiary not saved', this.reduceError(e), 'error');
        } finally {
            this.isSubmitting = false;
        }
    }
    async handleRemove() {
        try {
            await deactivateBeneficiary({ beneficiaryId: this.beneficiaryId });
            this.beneficiaries = await getMyBeneficiaries();
            this.beneficiaryId = undefined;
            notify(this, 'Beneficiary removed', 'The payee was removed from your list.', 'success');
        } catch (e) {
            notify(this, 'Could not remove', this.reduceError(e), 'error');
        }
    }
    get destinationOptions() {
        return this.destinations
            .filter((d) => {
                const from = this.accounts.find((a) => a.id === this.fromAccountId);
                return !from || d.accountId !== from.id;
            })
            .map((d) => ({ label: d.label, value: d.accountNumber }));
    }
    get beneficiaryOptions() {
        return this.beneficiaries.map((b) => ({ label: b.name + ' - ' + (b.bankName || '') + ' ' + b.maskedAccount, value: b.id }));
    }
    get isInternal() { return this.mode === 'INTERNAL'; }

    async load() {
        try {
            const [accounts, beneficiaries, destinations] = await Promise.all([getMyAccounts(), getMyBeneficiaries(), getDestinationAccounts()]);
            this.destinations = destinations;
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
        if (!validateForm(this.template, 'lightning-combobox, lightning-input[name="amount"], lightning-input[name="remarks"]')) {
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
            this.beneficiaryId = undefined;
            this.mode = 'INTERNAL';
            this.receipt = undefined;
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
