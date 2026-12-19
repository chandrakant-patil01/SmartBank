/**
 * Writes immutable audit records. Audit_Log__c has no edit/delete permission for any role and
 * a trigger blocks update/delete.
 */
public without sharing class AuditService {

    public static String newCorrelationId() {
        return 'C' + String.valueOf(Math.abs(Crypto.getRandomLong()));
    }

    public static Audit_Log__c build(String action, String objectApiName, Id recordId, String details, String severity) {
        return new Audit_Log__c(
            Action__c = action,
            Object_API_Name__c = objectApiName,
            Record_Id__c = recordId == null ? null : String.valueOf(recordId),
            Details__c = details == null ? null : details.left(5000),
            Performed_By__c = UserInfo.getUserId(),
            Performed_At__c = System.now(),
            Severity__c = String.isBlank(severity) ? 'Info' : severity,
            Correlation_Id__c = newCorrelationId()
        );
    }

    public static void log(String action, String objectApiName, Id recordId, String details, String severity) {
        insert build(action, objectApiName, recordId, details, severity);
    }

    public static void insertAll(List<Audit_Log__c> logs) {
        if (logs != null && !logs.isEmpty()) {
            insert logs;
        }
    }
}
