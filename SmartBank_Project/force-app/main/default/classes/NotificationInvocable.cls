/** Lets Flows queue a SmartBank in-app notification (delivered by the post-commit Queueable). */
public without sharing class NotificationInvocable {

    public class Input {
        @InvocableVariable(required=true label='Customer (Contact Id)')
        public Id customerId;
        @InvocableVariable(required=true label='Subject')
        public String subject;
        @InvocableVariable(label='Body')
        public String body;
        @InvocableVariable(label='Delivery key (unique, prevents duplicates)')
        public String deliveryKey;
    }

    @InvocableMethod(label='Queue SmartBank Notification' description='Creates an in-app notification and starts post-commit delivery.')
    public static void queue(List<Input> inputs) {
        List<Notification__c> notes = new List<Notification__c>();
        for (Input i : inputs) {
            notes.add(NotificationService.build(i.customerId, i.subject, i.body, 'In-App', null, i.deliveryKey));
        }
        NotificationService.queue(notes);
    }
}
