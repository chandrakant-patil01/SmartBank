/**
 * Tells SmartBank staff that a customer request is waiting.
 * Sends a Salesforce bell notification (custom notification type SmartBank_Staff_Alert).
 * Never throws: an alert failure must not roll back the customer's request.
 */
public without sharing class StaffAlertService {

    private static final String TYPE_NAME = 'SmartBank_Staff_Alert';
    private static final Set<String> ALL_STAFF = new Set<String>{ 'SmartBank_Employee', 'SmartBank_Manager', 'SmartBank_Admin' };
    private static final Set<String> MANAGERS = new Set<String>{ 'SmartBank_Manager', 'SmartBank_Admin' };

    public static void notifyStaff(String title, String body, Id targetRecordId, Boolean managersOnly) {
        try {
            List<CustomNotificationType> types = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = :TYPE_NAME LIMIT 1];
            if (types.isEmpty()) {
                return;
            }
            Set<String> recipients = new Set<String>();
            for (PermissionSetAssignment a : [
                SELECT AssigneeId FROM PermissionSetAssignment
                WHERE PermissionSet.Name IN :(managersOnly == true ? MANAGERS : ALL_STAFF) AND Assignee.IsActive = true
                LIMIT 500
            ]) {
                recipients.add(String.valueOf(a.AssigneeId));
            }
            if (recipients.isEmpty()) {
                return;
            }
            Messaging.CustomNotification n = new Messaging.CustomNotification();
            n.setNotificationTypeId(types[0].Id);
            n.setTitle(title == null ? 'SmartBank request' : title.left(250));
            n.setBody(body == null ? '' : body.left(750));
            n.setTargetId(targetRecordId);
            n.send(recipients);
        } catch (Exception e) {
            System.debug(LoggingLevel.WARN, 'Staff alert not sent: ' + e.getMessage());
        }
    }
}
