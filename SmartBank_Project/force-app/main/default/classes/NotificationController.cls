public with sharing class NotificationController {

    public class NotificationView {
        @AuraEnabled public Id id;
        @AuraEnabled public String subject;
        @AuraEnabled public String body;
        @AuraEnabled public Boolean isRead;
        @AuraEnabled public Datetime createdDate;
    }

    @AuraEnabled
    public static List<NotificationView> getMyNotifications() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<NotificationView> out = new List<NotificationView>();
            for (Notification__c n : [
                SELECT Id, Subject__c, Body__c, Is_Read__c, CreatedDate FROM Notification__c
                WHERE Customer__c = :contactId AND Status__c IN ('Delivered', 'Pending') AND Channel__c = 'In-App'
                WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 50
            ]) {
                NotificationView v = new NotificationView();
                v.id = n.Id;
                v.subject = n.Subject__c;
                v.body = n.Body__c;
                v.isRead = n.Is_Read__c;
                v.createdDate = n.CreatedDate;
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static void markAllRead() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<Notification__c> unread = [SELECT Id FROM Notification__c WHERE Customer__c = :contactId AND Is_Read__c = false WITH USER_MODE LIMIT 200];
            for (Notification__c n : unread) {
                n.Is_Read__c = true;
            }
            Database.update(unread, AccessLevel.USER_MODE);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
