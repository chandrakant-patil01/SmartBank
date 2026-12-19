trigger LedgerEntryTrigger on Ledger_Entry__c (before insert, before update, before delete) {
    if (Trigger.isInsert) {
        LedgerEntryTriggerHandler.beforeInsert(Trigger.new);
    } else if (Trigger.isUpdate) {
        LedgerEntryTriggerHandler.beforeUpdate(Trigger.new);
    } else {
        LedgerEntryTriggerHandler.beforeDelete(Trigger.old);
    }
}
