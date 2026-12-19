trigger AuditLogTrigger on Audit_Log__c (before update, before delete) {
    AuditLogTriggerHandler.blockChanges(Trigger.isDelete ? Trigger.old : Trigger.new);
}
