public without sharing class LedgerEntryTriggerHandler {

    public static void beforeInsert(List<Ledger_Entry__c> newList) {
        for (Ledger_Entry__c e : newList) {
            if (e.Posted_Date__c == null) {
                e.Posted_Date__c = System.now();
            }
        }
    }

    public static void beforeUpdate(List<Ledger_Entry__c> newList) {
        for (Ledger_Entry__c e : newList) {
            e.addError('Ledger entries are immutable. Use a controlled reversal transaction.');
        }
    }

    public static void beforeDelete(List<Ledger_Entry__c> oldList) {
        for (Ledger_Entry__c e : oldList) {
            e.addError('Ledger entries cannot be deleted. Use a controlled reversal transaction.');
        }
    }
}
