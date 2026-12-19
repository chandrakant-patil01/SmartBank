/** Aggregate metrics for the staff operations dashboard (respects the staff user's own access). */
public with sharing class OpsDashboardController {

    public class Bucket {
        @AuraEnabled public String label;
        @AuraEnabled public Integer count;
        @AuraEnabled public Decimal amount;
        public Bucket(String label, Integer count, Decimal amount) {
            this.label = label;
            this.count = count;
            this.amount = amount;
        }
    }

    public class Metrics {
        @AuraEnabled public List<Bucket> applicationsByStatus = new List<Bucket>();
        @AuraEnabled public List<Bucket> accountsByStatus = new List<Bucket>();
        @AuraEnabled public List<Bucket> transactionsLast7Days = new List<Bucket>();
        @AuraEnabled public List<Bucket> loansByStatus = new List<Bucket>();
        @AuraEnabled public Integer openReconciliationExceptions = 0;
        @AuraEnabled public Integer depositsInMaturityReview = 0;
        @AuraEnabled public Integer openCases = 0;
        @AuraEnabled public Integer failedNotifications = 0;
        @AuraEnabled public Integer pendingKyc = 0;
        @AuraEnabled public Datetime generatedAt;
    }

    @AuraEnabled
    public static Metrics getMetrics() {
        try {
            Metrics m = new Metrics();
            for (AggregateResult ar : [SELECT Status__c s, COUNT(Id) c FROM Account_Application__c WITH USER_MODE GROUP BY Status__c]) {
                m.applicationsByStatus.add(new Bucket((String) ar.get('s'), (Integer) ar.get('c'), null));
            }
            for (AggregateResult ar : [SELECT Status__c s, COUNT(Id) c, SUM(Ledger_Balance__c) b FROM Bank_Account__c WITH USER_MODE GROUP BY Status__c]) {
                m.accountsByStatus.add(new Bucket((String) ar.get('s'), (Integer) ar.get('c'), (Decimal) ar.get('b')));
            }
            Datetime since = System.now().addDays(-7);
            for (AggregateResult ar : [
                SELECT Transaction_Type__c t, COUNT(Id) c, SUM(Amount__c) a FROM Transaction__c
                WHERE Status__c = 'Posted' AND Posted_Date__c >= :since WITH USER_MODE GROUP BY Transaction_Type__c
            ]) {
                m.transactionsLast7Days.add(new Bucket((String) ar.get('t'), (Integer) ar.get('c'), (Decimal) ar.get('a')));
            }
            for (AggregateResult ar : [SELECT Status__c s, COUNT(Id) c, SUM(Principal_Amount__c) a FROM Loan__c WITH USER_MODE GROUP BY Status__c]) {
                m.loansByStatus.add(new Bucket((String) ar.get('s'), (Integer) ar.get('c'), (Decimal) ar.get('a')));
            }
            m.openReconciliationExceptions = [SELECT COUNT() FROM Reconciliation_Exception__c WHERE Status__c != 'Resolved' WITH USER_MODE];
            m.depositsInMaturityReview = [SELECT COUNT() FROM Fixed_Deposit__c WHERE Status__c = 'Maturity Review' WITH USER_MODE]
                + [SELECT COUNT() FROM Recurring_Deposit__c WHERE Status__c = 'Maturity Review' WITH USER_MODE];
            m.openCases = [SELECT COUNT() FROM Case WHERE IsClosed = false WITH USER_MODE];
            m.failedNotifications = [SELECT COUNT() FROM Notification__c WHERE Status__c = 'Failed' WITH USER_MODE];
            m.pendingKyc = [SELECT COUNT() FROM KYC_Document__c WHERE Status__c = 'Pending' WITH USER_MODE];
            m.generatedAt = System.now();
            return m;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
