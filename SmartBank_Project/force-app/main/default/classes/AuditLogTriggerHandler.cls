public without sharing class AuditLogTriggerHandler {
    public static void blockChanges(List<Audit_Log__c> records) {
        for (Audit_Log__c a : records) {
            a.addError('Audit log records cannot be modified or deleted.');
        }
    }
}
