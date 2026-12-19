/** Creates EMI reminders (deduplicated by delivery key) and marks overdue loans. */
public without sharing class LoanDueReviewBatch implements Database.Batchable<SObject>, Database.Stateful {
    private Integer processed = 0;
    private Integer failed = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date horizon = Date.today().addDays(BankingPolicyService.getInteger('LOAN_REMINDER_DAYS'));
        return Database.getQueryLocator([
            SELECT Id, Name, Customer__c, Next_Due_Date__c, EMI_Amount__c, Is_Overdue__c
            FROM Loan__c WHERE Status__c = 'Disbursed' AND Next_Due_Date__c != null AND Next_Due_Date__c <= :horizon
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Loan__c> scope) {
        List<Notification__c> notes = new List<Notification__c>();
        List<Loan__c> overdueUpdates = new List<Loan__c>();
        for (Loan__c l : scope) {
            processed++;
            Boolean overdue = l.Next_Due_Date__c < Date.today();
            if (overdue && !l.Is_Overdue__c) {
                overdueUpdates.add(new Loan__c(Id = l.Id, Is_Overdue__c = true));
            }
            notes.add(NotificationService.build(l.Customer__c,
                overdue ? 'EMI overdue' : 'EMI due soon',
                'EMI of INR ' + l.EMI_Amount__c + ' for ' + l.Name + (overdue ? ' was due on ' : ' is due on ') + l.Next_Due_Date__c + '. (Simulation)',
                'In-App', l.Id, 'LOANDUE:' + l.Id + ':' + String.valueOf(l.Next_Due_Date__c)));
        }
        if (!overdueUpdates.isEmpty()) {
            for (Database.SaveResult sr : Database.update(overdueUpdates, false)) {
                if (!sr.isSuccess()) {
                    failed++;
                }
            }
        }
        NotificationService.queue(notes);
    }

    public void finish(Database.BatchableContext bc) {
        AsyncJobLogger.log('LoanDueReviewBatch', processed, failed, 'Loan due reminders processed.', bc.getJobId());
    }
}
