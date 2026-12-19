trigger TransactionTrigger on Transaction__c (before insert, before update, before delete) {
    if (Trigger.isInsert) {
        TransactionTriggerHandler.beforeInsert(Trigger.new);
    } else if (Trigger.isUpdate) {
        TransactionTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
    } else {
        TransactionTriggerHandler.beforeDelete(Trigger.old);
    }
}
