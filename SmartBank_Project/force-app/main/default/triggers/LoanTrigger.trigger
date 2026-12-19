trigger LoanTrigger on Loan__c (before update) {
    LoanTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
}
