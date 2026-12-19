public without sharing class TransactionTriggerHandler {

    public static void beforeInsert(List<Transaction__c> newList) {
        for (Transaction__c t : newList) {
            if (String.isBlank(t.Transaction_Reference__c)) {
                t.Transaction_Reference__c = 'SB' + System.now().formatGmt('yyMMddHHmmss') + String.valueOf(Math.mod(Math.abs(Crypto.getRandomLong()), 900000L) + 100000L);
            }
            if (t.Status__c != 'Pending' && t.Status__c != 'Posted') {
                t.Status__c.addError('A transaction can only be created as Pending or Posted.');
            }
        }
    }

    public static void beforeUpdate(List<Transaction__c> newList, Map<Id, Transaction__c> oldMap) {
        for (Transaction__c t : newList) {
            Transaction__c old = oldMap.get(t.Id);
            Boolean statusChanged = t.Status__c != old.Status__c;

            if (old.Status__c == 'Posted' || old.Status__c == 'Reversed' || old.Status__c == 'Failed') {
                if (protectedFieldChanged(t, old)) {
                    t.addError('Posted transactions cannot be edited. Use a controlled reversal.');
                    continue;
                }
                if (statusChanged && !(old.Status__c == 'Posted' && t.Status__c == 'Reversed' && FinancialContext.transactionStatusChangeAllowed)) {
                    t.Status__c.addError('Only the reversal service can change the status of a posted transaction.');
                }
            } else if (statusChanged && !(old.Status__c == 'Pending' && (t.Status__c == 'Posted' || t.Status__c == 'Failed'))) {
                t.Status__c.addError('Invalid transaction status change.');
            }
        }
    }

    public static void beforeDelete(List<Transaction__c> oldList) {
        for (Transaction__c t : oldList) {
            t.addError('Transactions cannot be deleted. Use a controlled reversal.');
        }
    }

    private static Boolean protectedFieldChanged(Transaction__c a, Transaction__c b) {
        return a.Amount__c != b.Amount__c
            || a.Charge_Amount__c != b.Charge_Amount__c
            || a.From_Account__c != b.From_Account__c
            || a.To_Account__c != b.To_Account__c
            || a.Transaction_Type__c != b.Transaction_Type__c
            || a.Transaction_Reference__c != b.Transaction_Reference__c
            || a.Idempotency_Key__c != b.Idempotency_Key__c
            || a.Customer__c != b.Customer__c
            || a.Reversal_Of__c != b.Reversal_Of__c;
    }
}
