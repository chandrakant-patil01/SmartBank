trigger AccountApplicationTrigger on Account_Application__c (before update, after update) {
    if (Trigger.isBefore) {
        AccountApplicationTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
    } else {
        AccountApplicationTriggerHandler.afterUpdate(Trigger.new, Trigger.oldMap);
    }
}
