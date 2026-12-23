import { LightningElement } from 'lwc';
import exportStatement from '@salesforce/apex/StatementExportController.exportStatement';
import getMyAccounts from '@salesforce/apex/SmartBankAccountController.getMyAccounts';
import { reduceError, accountOptions, downloadBase64 } from 'c/smartBankUtils';
import { notify, validateForm } from 'c/smartBankUtils';

const FORMATS = [{ label: 'CSV (spreadsheet)', value: 'CSV' }, { label: 'PDF', value: 'PDF' }];

export default class SmartBankStatements extends LightningElement {
    accounts = [];
    formatOptions = FORMATS;
    accountId;
    format = 'PDF';
    fromDate;
    toDate;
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

    async load() {
        try {
            this.accounts = await getMyAccounts();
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

    async handleDownload() {
        if (!validateForm(this.template)) {
            return;
        }
        this.error = undefined;
        this.info = undefined;
        this.isBusy = true;
        try {
            const file = await exportStatement({
                accountId: this.accountId, fromDate: this.fromDate || null, toDate: this.toDate || null, format: this.format
            });
            downloadBase64(file.fileName, file.mimeType, file.base64);
            this.info = 'Downloaded ' + file.fileName + ' (' + file.rowCount + ' entries).';
            this.fromDate = undefined;
            this.toDate = undefined;
            this.format = 'PDF';
        } catch (e) {
            this.error = reduceError(e);
        } finally {
            this.isBusy = false;
        }
    }
}
