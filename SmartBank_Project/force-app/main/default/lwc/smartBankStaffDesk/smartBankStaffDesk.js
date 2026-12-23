import { LightningElement } from 'lwc';
import cashDeposit from '@salesforce/apex/StaffOperationsController.cashDeposit';
import cashWithdrawal from '@salesforce/apex/StaffOperationsController.cashWithdrawal';
import reverseTransaction from '@salesforce/apex/StaffOperationsController.reverseTransaction';
import disburseLoan from '@salesforce/apex/StaffOperationsController.disburseLoan';
import clearCheque from '@salesforce/apex/StaffOperationsController.clearCheque';
import hasCash from '@salesforce/customPermission/Post_Cash_Operations';
import isManager from '@salesforce/customPermission/Approve_Manager_Level';
import submitCheque from '@salesforce/apex/StaffOperationsController.submitCheque';
import issueChequeBook from '@salesforce/apex/StaffOperationsController.issueChequeBook';
import processDepositMaturity from '@salesforce/apex/StaffOperationsController.processDepositMaturity';
import { notify } from 'c/smartBankUtils';

export default class SmartBankStaffDesk extends LightningElement {
    operationOptions = [{ label: 'Cash deposit', value: 'deposit' }, { label: 'Cash withdrawal', value: 'withdrawal' }];
    operation = 'deposit';
    accountNumber = '';
    amount;
    reference = '';
    txnRef = '';
    loanId = '';
    chequeId = '';
    bookId = '';
    depositId = '';
    chqNumber = '';
    chqAmount;
    chqConfirm;
    chqPayee = '';
    chqDeposit = '';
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
    reason = '';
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
    isBusy = false;
    requestKey = this.newKey();

    // Only employees (cash permission, no manager permission) see the cheque submission box.
    get showSubmitCheque() {
        return hasCash === true && isManager !== true;
    }

    handleChange(event) {
        const { name, value } = event.target;
        if (name === 'op') this.operation = value;
        else if (name === 'accountNumber') this.accountNumber = value;
        else if (name === 'amount') this.amount = value;
        else if (name === 'reference') this.reference = value;
        else if (name === 'txnRef') this.txnRef = value;
        else if (['loanId', 'chequeId', 'bookId', 'depositId', 'chqNumber', 'chqAmount', 'chqConfirm', 'chqPayee', 'chqDeposit'].includes(name)) this[name] = value;
        else if (name === 'reason') this.reason = value;
    }

    async handleCash() {
        await this.run(async () => {
            const fn = this.operation === 'deposit' ? cashDeposit : cashWithdrawal;
            const result = await fn({ accountNumber: this.accountNumber, amount: Number(this.amount), reference: this.reference, requestKey: this.requestKey });
            this.requestKey = this.newKey();
            this.amount = undefined;
            return result;
        });
    }

    async handleReverse() {
        await this.run(() => reverseTransaction({ transactionReference: this.txnRef, reason: this.reason }));
    }

    async handleDisburse() { await this.run(() => disburseLoan({ loanId: this.loanId })); }
    async handleSubmitCheque() {
        this.info = undefined;
        await this.run(async () => {
            this.info = await submitCheque({
                chequeRecordNumber: this.chqNumber,
                amount: Number(this.chqAmount),
                confirmAmount: Number(this.chqConfirm),
                payee: this.chqPayee,
                depositAccountNumber: this.chqDeposit
            });
            this.chqNumber = '';
            this.chqAmount = undefined;
            this.chqConfirm = undefined;
            this.chqPayee = '';
            this.chqDeposit = '';
            return undefined;
        });
    }
    async handleClearCheque() { await this.run(() => clearCheque({ chequeId: this.chequeId })); }
    async handleMaturity() { await this.run(() => processDepositMaturity({ depositId: this.depositId })); }
    async handleIssueBook() {
        this.info = undefined;
        await this.run(async () => {
            const n = await issueChequeBook({ chequeBookId: this.bookId });
            this.info = 'Cheque book issued with ' + n + ' leaves.';
            return undefined;
        });
    }

    async run(action) {
        this.error = undefined;
        this.info = undefined;
        this.receipt = undefined;
        this.isBusy = true;
        try {
            this.receipt = await action();
            if (this.receipt && this.receipt.reference) {
                notify(this, 'Posted', 'Reference ' + this.receipt.reference + ' · ' + this.receipt.status, 'success');
            }
        } catch (e) {
            this.error = (e && e.body && e.body.message) || (e && e.message) || 'Unexpected error';
        } finally {
            this.isBusy = false;
        }
    }

    newKey() {
        if (typeof crypto !== 'undefined' && crypto.randomUUID) {
            return crypto.randomUUID();
        }
        return 'k' + Date.now() + Math.random().toString(36).slice(2, 12);
    }
}
