/** Flags (never freezes) accounts with no activity for DORMANCY_DAYS so staff can review them. */
public without sharing class DormantAccountReviewBatch implements Database.Batchable<SObject>, Database.Stateful {
    private Integer processed = 0;
    private Integer failed = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Datetime cutoff = System.now().addDays(-BankingPolicyService.getInteger('DORMANCY_DAYS'));
        return Database.getQueryLocator([
            SELECT Id FROM Bank_Account__c
            WHERE Status__c = 'Active' AND Dormancy_Review_Flag__c = false
              AND ((Last_Activity_Date__c != null AND Last_Activity_Date__c < :cutoff)
                OR (Last_Activity_Date__c = null AND CreatedDate < :cutoff))
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Bank_Account__c> scope) {
        List<Bank_Account__c> updates = new List<Bank_Account__c>();
        for (Bank_Account__c a : scope) {
            updates.add(new Bank_Account__c(Id = a.Id, Dormancy_Review_Flag__c = true));
        }
        List<Audit_Log__c> audits = new List<Audit_Log__c>();
        Database.SaveResult[] results = Database.update(updates, false);
        for (Integer i = 0; i < results.size(); i++) {
            processed++;
            if (results[i].isSuccess()) {
                audits.add(AuditService.build('DORMANCY_REVIEW_FLAGGED', 'Bank_Account__c', updates[i].Id, 'Flagged for dormancy review (no automatic status change).', 'Info'));
            } else {
                failed++;
            }
        }
        AuditService.insertAll(audits);
    }

    public void finish(Database.BatchableContext bc) {
        AsyncJobLogger.log('DormantAccountReviewBatch', processed, failed, 'Dormancy review flags set.', bc.getJobId());
    }
}
