/**
 * Creates Notification__c rows (inside the business transaction) and starts post-commit delivery.
 * Delivery itself runs in NotificationDeliveryQueueable, which only starts after the commit.
 * A unique Delivery_Key__c suppresses duplicate notifications on retry.
 */
public without sharing class NotificationService {

    public static Notification__c build(Id customerId, String subject, String body, String channel, Id relatedId, String deliveryKey) {
        return new Notification__c(
            Customer__c = customerId,
            Subject__c = subject == null ? null : subject.left(255),
            Body__c = body == null ? null : body.left(4000),
            Channel__c = String.isBlank(channel) ? 'In-App' : channel,
            Status__c = 'Pending',
            Attempts__c = 0,
            Related_Record_Id__c = relatedId == null ? null : String.valueOf(relatedId),
            Delivery_Key__c = deliveryKey
        );
    }

    /** Inserts notifications (duplicates by Delivery_Key__c are skipped) and enqueues delivery once. */
    public static void queue(List<Notification__c> notifications) {
        if (notifications == null || notifications.isEmpty()) {
            return;
        }
        List<Notification__c> toInsert = new List<Notification__c>();
        Set<String> seen = new Set<String>();
        for (Notification__c n : notifications) {
            if (n.Customer__c == null) {
                continue;
            }
            if (String.isNotBlank(n.Delivery_Key__c)) {
                if (seen.contains(n.Delivery_Key__c)) {
                    continue;
                }
                seen.add(n.Delivery_Key__c);
            }
            toInsert.add(n);
        }
        if (toInsert.isEmpty()) {
            return;
        }
        Database.SaveResult[] results = Database.insert(toInsert, false);
        Boolean anyInserted = false;
        for (Database.SaveResult sr : results) {
            if (sr.isSuccess()) {
                anyInserted = true;
            }
        }
        if (anyInserted) {
            NotificationDeliveryQueueable.enqueueOnce();
        }
    }
}
