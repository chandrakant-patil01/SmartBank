/**
 * Post-commit, NON-financial follow-up after account approval: customer notification and audit trail.
 * One consolidated job per approval batch (never one job per record).
 */
public without sharing class ApplicationFollowUpQueueable implements Queueable {
    private Set<Id> applicationIds;

    public ApplicationFollowUpQueueable(Set<Id> applicationIds) {
        this.applicationIds = applicationIds;
    }

    public void execute(QueueableContext context) {
        List<Notification__c> notes = new List<Notification__c>();
        for (Account_Application__c a : [
            SELECT Id, Customer__c, Account_Type__c, Created_Bank_Account__r.Account_Number__c
            FROM Account_Application__c WHERE Id IN :applicationIds AND Created_Bank_Account__c != null
        ]) {
            notes.add(NotificationService.build(
                a.Customer__c,
                'Your SmartBank account is active',
                'Your ' + a.Account_Type__c + ' account ' + MaskingUtil.maskAccount(a.Created_Bank_Account__r.Account_Number__c) + ' has been approved and activated. (Simulation)',
                'In-App', a.Id, 'APP-APPROVED:' + a.Id));
        }
        NotificationService.queue(notes);
        AsyncJobLogger.log('ApplicationFollowUpQueueable', applicationIds.size(), 0, notes.size() + ' notification(s) queued', context.getJobId());
    }
}
