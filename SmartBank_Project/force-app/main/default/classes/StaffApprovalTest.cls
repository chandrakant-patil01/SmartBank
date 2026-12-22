@IsTest
private class StaffApprovalTest {

    @IsTest
    static void queueAndDecisions() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Approver');
        Bank_Account__c acc = TestDataFactory.account(c.Id, br.Id, 1000);
        User staff = TestDataFactory.staffUser('SmartBank_Admin');
        Test.startTest();
        System.runAs(staff) {
            Loan__c loan = new Loan__c(Customer__c = c.Id, Bank_Account__c = acc.Id, Loan_Type__c = 'Personal', Status__c = 'Submitted',
                Principal_Amount__c = 10000, Annual_Interest_Rate__c = 12, Tenure_Months__c = 12);
            insert loan;
            Bank_Card__c card = new Bank_Card__c(Customer__c = c.Id, Bank_Account__c = acc.Id, Card_Last4__c = '1234', Card_Type__c = 'Debit',
                Status__c = 'Requested', Expiry_Month_Year__c = '01/30');
            insert card;

            List<StaffApprovalController.QueueItem> q = StaffApprovalController.getQueue();
            System.assert(q.size() >= 2, 'Loan and card should be in the queue');

            System.assertEquals('Request approved.', StaffApprovalController.decide(loan.Id, 'approve', 'ok'));
            System.assertEquals('Approved', [SELECT Status__c FROM Loan__c WHERE Id = :loan.Id].Status__c);
            StaffApprovalController.decide(card.Id, 'reject', null);
            System.assertEquals('Blocked', [SELECT Status__c FROM Bank_Card__c WHERE Id = :card.Id].Status__c);
            try {
                StaffApprovalController.decide(loan.Id, 'maybe', null);
                System.assert(false, 'invalid action must fail');
            } catch (AuraHandledException e) {
                System.assert(true);
            }
        }
        Test.stopTest();
    }

    @IsTest
    static void alertNeverThrows() {
        StaffAlertService.notifyStaff('Test', 'Body', null, false);
        System.assert(true);
    }
}
