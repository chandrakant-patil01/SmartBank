/** Starts monthly jobs. Schedule once from Anonymous Apex:  MonthlyBankingScheduler.scheduleMonthly(); */
public without sharing class MonthlyBankingScheduler implements Schedulable {

    public static String scheduleMonthly() {
        return System.schedule('SmartBank Monthly Jobs', '0 0 2 1 * ?', new MonthlyBankingScheduler());
    }

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new DormantAccountReviewBatch(), 200);
    }
}
