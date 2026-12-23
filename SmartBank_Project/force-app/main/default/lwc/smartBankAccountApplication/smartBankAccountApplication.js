import { LightningElement } from 'lwc';
import getBranches from '@salesforce/apex/AccountApplicationController.getBranches';
import getMyApplications from '@salesforce/apex/AccountApplicationController.getMyApplications';
import submitApplication from '@salesforce/apex/AccountApplicationController.submitApplication';
import { notify, validateForm } from 'c/smartBankUtils';

export default class SmartBankAccountApplication extends LightningElement {
    typeOptions = [{ label: 'Savings', value: 'Savings' }, { label: 'Current', value: 'Current' }];
    branches = [];
    applications = [];
    accountType = 'Savings';
    branchId;
    nomineeName = '';
    nomineeRelationship = '';
    declaration = false;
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
    _success;
    get success() {
        return this._success;
    }
    set success(value) {
        this._success = value;
        if (value) {
            notify(this, 'Done', value, 'success');
        }
    }
    isSubmitting = false;

    connectedCallback() {
        this.load();
    }

    get branchOptions() {
        return this.branches.map((b) => ({ label: b.name + (b.city ? ' - ' + b.city : ''), value: b.id }));
    }

    async load() {
        try {
            const [branches, applications] = await Promise.all([getBranches(), getMyApplications()]);
            this.branches = branches;
            this.applications = applications;
        } catch (e) {
            this.error = this.reduceError(e);
        }
    }

    handleChange(event) {
        const { name, value, checked } = event.target;
        if (name === 'accountType') this.accountType = value;
        else if (name === 'branch') this.branchId = value;
        else if (name === 'nomineeName') this.nomineeName = value;
        else if (name === 'nomineeRelationship') this.nomineeRelationship = value;
        else if (name === 'declaration') this.declaration = checked;
    }

    async handleSubmit() {
        this.error = undefined;
        this.success = undefined;
        if (!validateForm(this.template)) {
            return;
        }
        this.isSubmitting = true;
        try {
            await submitApplication({
                accountType: this.accountType,
                branchId: this.branchId,
                nomineeName: this.nomineeName,
                nomineeRelationship: this.nomineeRelationship,
                declarationAccepted: this.declaration
            });
            this.success = 'Application submitted. We will notify you once it has been reviewed.';
            this.accountType = 'Savings';
            this.branchId = undefined;
            this.nomineeName = '';
            this.nomineeRelationship = '';
            this.declaration = false;
            this.applications = await getMyApplications();
        } catch (e) {
            this.error = this.reduceError(e);
        } finally {
            this.isSubmitting = false;
        }
    }

    reduceError(e) {
        return (e && e.body && e.body.message) || (e && e.message) || 'Unexpected error';
    }
}
