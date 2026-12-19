/** Starts the daily jobs. Schedule once from Anonymous Apex:  DailyBankingScheduler.scheduleDaily(); */
public without sharing class DailyBankingScheduler implements Schedulable {

    public static String scheduleDaily() {
        return System.schedule('SmartBank Daily Jobs', '0 30 1 * * ?', new DailyBankingScheduler());
    }

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new DailyLedgerReconciliationBatch(), 200);
        Database.executeBatch(new DepositMaturityBatch('Fixed_Deposit__c'), 200);
        Database.executeBatch(new DepositMaturityBatch('Recurring_Deposit__c'), 200);
        Database.executeBatch(new LoanDueReviewBatch(), 200);
    }
}
