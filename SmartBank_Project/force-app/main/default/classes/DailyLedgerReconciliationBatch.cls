public without sharing class DailyLedgerReconciliationBatch implements Database.Batchable<SObject>, Database.Stateful {
    private Integer processed = 0;
    private Integer exceptionsFound = 0;
    private Integer failedChunks = 0;
    private String lastError;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([SELECT Id, Ledger_Balance__c FROM Bank_Account__c WHERE Status__c != 'Pending Activation']);
    }

    public void execute(Database.BatchableContext bc, List<Bank_Account__c> scope) {
        try {
            exceptionsFound += ReconciliationService.reconcile(scope, Date.today());
            processed += scope.size();
        } catch (Exception e) {
            failedChunks++;
            lastError = e.getMessage();
        }
    }

    public void finish(Database.BatchableContext bc) {
        AsyncJobLogger.log('DailyLedgerReconciliationBatch', processed, failedChunks,
            exceptionsFound + ' exception(s) found' + (lastError == null ? '' : '; last error: ' + lastError), bc.getJobId());
    }
}
