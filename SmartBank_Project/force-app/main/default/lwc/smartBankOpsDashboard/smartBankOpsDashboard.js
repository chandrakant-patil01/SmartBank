import { LightningElement } from 'lwc';
import getMetrics from '@salesforce/apex/OpsDashboardController.getMetrics';
import { reduceError } from 'c/smartBankUtils';

export default class SmartBankOpsDashboard extends LightningElement {
    metrics;
    error;
    isLoading = false;

    connectedCallback() {
        this.refresh();
    }

    async refresh() {
        this.isLoading = true;
        this.error = undefined;
        try {
            this.metrics = await getMetrics();
        } catch (e) {
            this.error = reduceError(e);
        } finally {
            this.isLoading = false;
        }
    }

    get tiles() {
        const m = this.metrics;
        if (!m) {
            return [];
        }
        return [
            { key: 'recon', label: 'Open reconciliation exceptions', value: m.openReconciliationExceptions, warn: m.openReconciliationExceptions > 0 },
            { key: 'kyc', label: 'KYC documents pending', value: m.pendingKyc, warn: false },
            { key: 'mat', label: 'Deposits in maturity review', value: m.depositsInMaturityReview, warn: m.depositsInMaturityReview > 0 },
            { key: 'cases', label: 'Open support cases', value: m.openCases, warn: false },
            { key: 'notif', label: 'Failed notifications', value: m.failedNotifications, warn: m.failedNotifications > 0 }
        ].map((t) => ({ ...t, css: t.warn ? 'slds-box slds-theme_warning' : 'slds-box' }));
    }

    decorate(list) {
        return (list || []).map((b) => ({ ...b, key: b.label || 'none', label: b.label || '(none)', hasAmount: b.amount !== null && b.amount !== undefined }));
    }

    get applications() { return this.decorate(this.metrics && this.metrics.applicationsByStatus); }
    get accounts() { return this.decorate(this.metrics && this.metrics.accountsByStatus); }
    get transactions() { return this.decorate(this.metrics && this.metrics.transactionsLast7Days); }
    get loans() { return this.decorate(this.metrics && this.metrics.loansByStatus); }
}
