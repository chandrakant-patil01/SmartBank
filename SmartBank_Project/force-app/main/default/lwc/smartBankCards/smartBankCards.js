import { LightningElement } from 'lwc';
import getMyCards from '@salesforce/apex/CardController.getMyCards';
import requestCard from '@salesforce/apex/CardController.requestCard';
import activateCard from '@salesforce/apex/CardController.activateCard';
import blockCard from '@salesforce/apex/CardController.blockCard';
import replaceCard from '@salesforce/apex/CardController.replaceCard';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import { reduceError, accountOptions } from 'c/smartBankUtils';
import { notify, validateForm } from 'c/smartBankUtils';

export default class SmartBankCards extends LightningElement {
    cards = [];
    accounts = [];
    accountId;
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
    get hasCards() { return this.cards.length > 0; }
    get rows() {
        return this.cards.map((c) => ({
            ...c,
            canActivate: c.status === 'Issued',
            canBlock: c.status === 'Active',
            canReplace: c.status === 'Blocked' || c.status === 'Active'
        }));
    }

    async load() {
        try {
            const [cards, accounts] = await Promise.all([getMyCards(), getMyAccounts()]);
            this.cards = cards;
            this.accounts = accounts;
            if (!this.accountId && this.options.length) {
                this.accountId = this.options[0].value;
            }
        } catch (e) {
            this.error = reduceError(e);
        }
    }

    handleAccount(event) { this.accountId = event.detail.value; }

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

    handleRequest() {
        if (!validateForm(this.template, 'lightning-combobox')) {
            return undefined;
        }
        return this.run(() => requestCard({ accountId: this.accountId }), 'Card requested (simulation).');
    }
    handleActivate(event) { const id = event.target.dataset.id; return this.run(() => activateCard({ cardId: id }), 'Card activated.'); }
    handleBlock(event) { const id = event.target.dataset.id; return this.run(() => blockCard({ cardId: id, reason: 'Blocked by customer' }), 'Card blocked.'); }
    handleReplace(event) { const id = event.target.dataset.id; return this.run(() => replaceCard({ cardId: id, reason: 'Replacement requested by customer' }), 'Replacement requested.'); }
}
