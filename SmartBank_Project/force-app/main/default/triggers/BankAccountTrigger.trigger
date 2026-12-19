trigger BankAccountTrigger on Bank_Account__c (before insert, before update) {
    if (Trigger.isInsert) {
        BankAccountTriggerHandler.beforeInsert(Trigger.new);
    } else {
        BankAccountTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
    }
}
