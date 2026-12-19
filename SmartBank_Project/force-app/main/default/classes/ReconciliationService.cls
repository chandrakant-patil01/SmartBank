/**
 * Compares each account's balance projection against the balance recomputed from its immutable ledger.
 * Mismatches create/refresh a Reconciliation_Exception__c (one per account per day). Posted history is never altered.
 */
public without sharing class ReconciliationService {

    public static Integer reconcile(List<Bank_Account__c> accounts, Date runDate) {
        if (accounts == null || accounts.isEmpty()) {
            return 0;
        }
        Set<Id> ids = new Set<Id>();
        for (Bank_Account__c a : accounts) {
            ids.add(a.Id);
        }
        Map<Id, Decimal> fromLedger = BalanceService.balancesFromLedger(ids);
        List<Reconciliation_Exception__c> exceptions = new List<Reconciliation_Exception__c>();
        for (Bank_Account__c a : accounts) {
            Decimal expected = fromLedger.get(a.Id).setScale(2, RoundingMode.HALF_EVEN);
            Decimal actual = (a.Ledger_Balance__c == null ? 0 : a.Ledger_Balance__c).setScale(2, RoundingMode.HALF_EVEN);
            if (expected != actual) {
                exceptions.add(new Reconciliation_Exception__c(
                    Bank_Account__c = a.Id,
                    Expected_Balance__c = expected,
                    Actual_Balance__c = actual,
                    Run_Date__c = runDate,
                    Exception_Type__c = 'Balance Mismatch',
                    Status__c = 'Open',
                    Exception_Key__c = String.valueOf(a.Id) + ':' + String.valueOf(runDate).left(10)
                ));
            }
        }
        if (!exceptions.isEmpty()) {
            Database.upsert(exceptions, Reconciliation_Exception__c.Exception_Key__c, false);
        }
        return exceptions.size();
    }
}
