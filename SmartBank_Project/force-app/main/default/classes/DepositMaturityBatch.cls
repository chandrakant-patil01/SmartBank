/** Moves FD/RD deposits that reached maturity into "Maturity Review". Payout is a separate, controlled step. */
public without sharing class DepositMaturityBatch implements Database.Batchable<SObject>, Database.Stateful {
    private String objectApi;
    private Integer processed = 0;
    private Integer failed = 0;

    public DepositMaturityBatch(String objectApi) {
        if (objectApi != 'Fixed_Deposit__c' && objectApi != 'Recurring_Deposit__c') {
            throw new BankingException('Unsupported deposit object.');
        }
        this.objectApi = objectApi;
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator('SELECT Id, Customer__c, Status__c FROM ' + objectApi
            + ' WHERE Status__c = \'Active\' AND Maturity_Date__c <= TODAY');
    }

    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        for (SObject s : scope) {
            s.put('Status__c', 'Maturity Review');
        }
        Database.SaveResult[] results = Database.update(scope, false);
        List<Notification__c> notes = new List<Notification__c>();
        for (Integer i = 0; i < results.size(); i++) {
            processed++;
            if (results[i].isSuccess()) {
                notes.add(NotificationService.build((Id) scope[i].get('Customer__c'), 'Deposit reached maturity',
                    'Your deposit has reached its maturity date and is being processed. (Simulation)', 'In-App', scope[i].Id, 'MAT-REVIEW:' + scope[i].Id));
            } else {
                failed++;
            }
        }
        NotificationService.queue(notes);
    }

    public void finish(Database.BatchableContext bc) {
        AsyncJobLogger.log('DepositMaturityBatch ' + objectApi, processed, failed, 'Deposits moved to Maturity Review.', bc.getJobId());
    }
}
