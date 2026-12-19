/**
 * Maintains the balance projection on Bank_Account__c and recomputes balances from the ledger.
 * Only this class (via FinancialContext) is allowed to change Ledger_Balance__c / Available_Balance__c.
 */
public without sharing class BalanceService {

    /**
     * Writes new ledger balances. Available balance moves by the same delta (no holds are modelled).
     * Accounts must already be locked by the caller.
     */
    public static void applyBalances(Map<Id, Bank_Account__c> lockedAccounts, Map<Id, Decimal> newLedgerBalances, Datetime activityAt) {
        List<Bank_Account__c> updates = new List<Bank_Account__c>();
        for (Id accId : newLedgerBalances.keySet()) {
            Bank_Account__c acc = lockedAccounts.get(accId);
            if (acc == null) {
                continue;
            }
            Decimal newLedger = newLedgerBalances.get(accId).setScale(2, RoundingMode.HALF_EVEN);
            Decimal delta = newLedger - (acc.Ledger_Balance__c == null ? 0 : acc.Ledger_Balance__c);
            Decimal oldAvail = acc.Available_Balance__c == null ? 0 : acc.Available_Balance__c;
            updates.add(new Bank_Account__c(
                Id = accId,
                Ledger_Balance__c = newLedger,
                Available_Balance__c = (oldAvail + delta).setScale(2, RoundingMode.HALF_EVEN),
                Last_Activity_Date__c = activityAt
            ));
        }
        if (updates.isEmpty()) {
            return;
        }
        FinancialContext.balanceWriteAllowed = true;
        try {
            update updates;
        } finally {
            FinancialContext.balanceWriteAllowed = false;
        }
    }

    /** Recomputes the balance of each account purely from its ledger entries (credits minus debits). */
    public static Map<Id, Decimal> balancesFromLedger(Set<Id> accountIds) {
        Map<Id, Decimal> result = new Map<Id, Decimal>();
        for (Id i : accountIds) {
            result.put(i, 0);
        }
        for (AggregateResult ar : [
            SELECT Bank_Account__c acc, Entry_Type__c typ, SUM(Amount__c) total
            FROM Ledger_Entry__c
            WHERE Bank_Account__c IN :accountIds
            GROUP BY Bank_Account__c, Entry_Type__c
        ]) {
            Id accId = (Id) ar.get('acc');
            Decimal total = (Decimal) ar.get('total');
            if (total == null) {
                continue;
            }
            Decimal current = result.get(accId);
            result.put(accId, ((String) ar.get('typ')) == BankingConstants.CREDIT ? current + total : current - total);
        }
        return result;
    }
}
