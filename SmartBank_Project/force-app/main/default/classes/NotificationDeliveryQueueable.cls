/**
 * Post-commit delivery of pending notifications. In-App notifications are marked Delivered;
 * Email notifications are sent with Messaging.sendEmail. Failures are recorded and retried
 * (max 3 attempts, 1 minute apart). A notification failure never touches financial records.
 */
public without sharing class NotificationDeliveryQueueable implements Queueable {
    public static final Integer MAX_ATTEMPTS = 3;
    private static Boolean enqueuedInThisTransaction = false;

    private Integer attempt;

    public NotificationDeliveryQueueable() {
        this.attempt = 1;
    }

    public NotificationDeliveryQueueable(Integer attempt) {
        this.attempt = attempt;
    }

    /** At most one delivery job per transaction; it picks up all pending rows. */
    public static void enqueueOnce() {
        if (enqueuedInThisTransaction || Limits.getQueueableJobs() >= Limits.getLimitQueueableJobs()) {
            return;
        }
        enqueuedInThisTransaction = true;
        try {
            System.enqueueJob(new NotificationDeliveryQueueable());
        } catch (AsyncException ex) {
            // e.g. queueable chain depth reached; rows stay Pending and are picked up by the next delivery job
            System.debug(LoggingLevel.WARN, 'Notification delivery not enqueued: ' + ex.getMessage());
        }
    }

    public void execute(QueueableContext context) {
        Integer maxAttempts = MAX_ATTEMPTS;
        List<Notification__c> pending = [
            SELECT Id, Customer__c, Subject__c, Body__c, Channel__c, Status__c, Attempts__c, Customer__r.Email
            FROM Notification__c
            WHERE Status__c IN ('Pending', 'Failed') AND Attempts__c < :maxAttempts
            ORDER BY CreatedDate
            LIMIT 100
        ];
        if (pending.isEmpty()) {
            return;
        }

        List<Messaging.SingleEmailMessage> mails = new List<Messaging.SingleEmailMessage>();
        List<Notification__c> emailNotes = new List<Notification__c>();
        Integer failed = 0;
        Integer retryable = 0;

        for (Notification__c n : pending) {
            n.Attempts__c = (n.Attempts__c == null ? 0 : n.Attempts__c) + 1;
            if (n.Channel__c == 'Email') {
                String address = n.Customer__r == null ? null : n.Customer__r.Email;
                if (String.isBlank(address)) {
                    n.Status__c = 'Suppressed';
                    n.Last_Error__c = 'Customer has no email address.';
                    continue;
                }
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setToAddresses(new List<String>{ address });
                mail.setSubject(n.Subject__c);
                mail.setPlainTextBody((n.Body__c == null ? '' : n.Body__c) + '\n\n' + BankingConstants.SIMULATION_NOTICE);
                mail.setSaveAsActivity(false);
                mails.add(mail);
                emailNotes.add(n);
            } else {
                n.Status__c = 'Delivered';
                n.Delivered_At__c = System.now();
                n.Last_Error__c = null;
            }
        }

        if (!mails.isEmpty()) {
            try {
                List<Messaging.SendEmailResult> results = Messaging.sendEmail(mails, false);
                for (Integer i = 0; i < results.size(); i++) {
                    Notification__c n = emailNotes[i];
                    if (results[i].isSuccess()) {
                        n.Status__c = 'Delivered';
                        n.Delivered_At__c = System.now();
                        n.Last_Error__c = null;
                    } else {
                        n.Status__c = 'Failed';
                        List<Messaging.SendEmailError> errs = results[i].getErrors();
                        n.Last_Error__c = errs.isEmpty() ? 'Unknown email error' : errs[0].getMessage().left(255);
                    }
                }
            } catch (Exception ex) {
                for (Notification__c n : emailNotes) {
                    n.Status__c = 'Failed';
                    n.Last_Error__c = ex.getMessage().left(255);
                }
            }
        }

        for (Notification__c n : pending) {
            if (n.Status__c == 'Failed') {
                failed++;
                if (n.Attempts__c < MAX_ATTEMPTS) {
                    retryable++;
                }
            }
        }

        Database.update(pending, false);

        insert new Async_Job_Log__c(
            Job_Type__c = 'NotificationDeliveryQueueable',
            Status__c = failed == 0 ? 'Success' : 'Partial',
            Attempt__c = attempt,
            Async_Job_Id__c = context == null ? null : String.valueOf(context.getJobId()),
            Run_At__c = System.now(),
            Records_Processed__c = pending.size(),
            Records_Failed__c = failed,
            Details__c = failed == 0 ? 'All notifications processed.' : failed + ' notification(s) failed; ' + retryable + ' will be retried.'
        );

        if (retryable > 0 && attempt < MAX_ATTEMPTS && Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
            try {
                System.enqueueJob(new NotificationDeliveryQueueable(attempt + 1), 1);
            } catch (AsyncException ex) {
                System.debug(LoggingLevel.WARN, 'Retry not enqueued: ' + ex.getMessage());
            }
        }
    }
}
