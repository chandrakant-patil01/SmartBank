import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import setDefaultAccount from '@salesforce/apex/SmartBankAccountController.setDefaultAccount';
import getTransactions from '@salesforce/apex/TransactionController.getTransactions';
import { notify } from 'c/smartBankUtils';

const COLUMNS = [
    { label: 'Date', fieldName: 'postedDate', type: 'date', typeAttributes: { year: 'numeric', month: 'short', day: '2-digit', hour: '2-digit', minute: '2-digit' } },
    { label: 'Reference', fieldName: 'reference' },
    { label: 'Type', fieldName: 'transactionType' },
    { label: 'Details', fieldName: 'narrative' },
    { label: 'Debit', fieldName: 'debit', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Credit', fieldName: 'credit', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Balance', fieldName: 'balanceAfter', type: 'currency', typeAttributes: { currencyCode: 'INR' } }
];

export default class SmartBankDashboard extends LightningElement {
    columns = COLUMNS;
    simulationNotice = 'SmartBank is a simulation. No real money moves.';
    rawAccounts = [];
    rows = [];
    selectedId;
    isLoading = false;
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

    connectedCallback() {
        this.loadAccounts();
    }

    @api
    refresh() {
        return this.loadAccounts();
    }

    get accounts() {
        return this.rawAccounts.map((a) => {
            const isSelected = a.id === this.selectedId;
            return {
                ...a,
                isSelected,
                tileClass: isSelected ? 'sb-acct sb-acct-sel' : 'sb-acct'
            };
        });
    }
    get noAccounts() { return !this.isLoading && !this.error && this.rawAccounts.length === 0; }
    get selectedAccount() { return this.rawAccounts.find((a) => a.id === this.selectedId); }
    get selectedIsDefault() { return !!(this.selectedAccount && this.selectedAccount.isDefault); }
    get hasRows() { return this.rows.length > 0; }

    async loadAccounts() {
        this.isLoading = true;
        this.error = undefined;
        try {
            this.rawAccounts = await getMyAccounts();
            if (!this.rawAccounts.some((a) => a.id === this.selectedId)) {
                const def = this.rawAccounts.find((a) => a.isDefault) || this.rawAccounts[0];
                this.selectedId = def ? def.id : undefined;
            }
            await this.loadTransactions();
        } catch (e) {
            this.error = this.reduceError(e);
        } finally {
            this.isLoading = false;
        }
    }

    async loadTransactions() {
        if (!this.selectedId) {
            this.rows = [];
            return;
        }
        this.rows = await getTransactions({ accountId: this.selectedId, pageSize: 10, offset: 0 });
    }

    async handleSelect(event) {
        this.selectedId = event.currentTarget.dataset.id;
        this.isLoading = true;
        try {
            await this.loadTransactions();
        } catch (e) {
            this.error = this.reduceError(e);
        } finally {
            this.isLoading = false;
        }
    }

    handleRefresh() {
        this.loadAccounts();
    }

    async handleMakeDefault() {
        try {
            await setDefaultAccount({ accountId: this.selectedId });
            this.dispatchEvent(new ShowToastEvent({ title: 'Default account updated', variant: 'success' }));
            await this.loadAccounts();
        } catch (e) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Could not update', message: this.reduceError(e), variant: 'error' }));
        }
    }

    reduceError(e) {
        return (e && e.body && e.body.message) || (e && e.message) || 'Unexpected error';
    }
}
