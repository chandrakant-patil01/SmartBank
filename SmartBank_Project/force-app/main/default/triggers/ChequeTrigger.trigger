trigger ChequeTrigger on Cheque__c (before update) {
    ChequeTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
}
