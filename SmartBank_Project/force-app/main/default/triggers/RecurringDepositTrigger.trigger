trigger RecurringDepositTrigger on Recurring_Deposit__c (before update) {
    DepositTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
}
