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
    static void chequeBookAndChequeFlow() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Cheque');
        Bank_Account__c drawer = TestDataFactory.account(c.Id, br.Id, 5000);
        Contact c2 = TestDataFactory.customer('Payee');
        Bank_Account__c dep = TestDataFactory.account(c2.Id, br.Id, 0);
        Cheque_Book__c book = new Cheque_Book__c(Customer__c = c.Id, Bank_Account__c = drawer.Id, Status__c = 'Requested', Leaves__c = 10);
        insert book;
        User mgr = TestDataFactory.staffUser('SmartBank_Manager');
        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        Test.startTest();
        System.runAs(emp) {
            try {
                ChequeService.issueChequeBook(book.Id);
                System.assert(false, 'issue before approval must fail');
            } catch (BankingException e) {
                System.assert(e.getMessage().contains('manager'));
            }
        }
        System.runAs(mgr) {
            StaffApprovalController.decide(book.Id, 'approve', null);
            System.assertEquals('Approved', [SELECT Status__c FROM Cheque_Book__c WHERE Id = :book.Id].Status__c);
        }
        System.runAs(emp) {
            StaffApprovalController.decide(book.Id, 'approve', null);
            System.assertEquals('Issued', [SELECT Status__c FROM Cheque_Book__c WHERE Id = :book.Id].Status__c);
            Cheque__c chq = [SELECT Name FROM Cheque__c WHERE Cheque_Book__c = :book.Id LIMIT 1];
            try {
                ChequeService.submitForManager(chq.Name, 100, 90, 'Payee', TestDataFactory.reload(dep.Id).Account_Number__c);
                System.assert(false, 'mismatched confirm amount must fail');
            } catch (BankingException e) {
                System.assert(e.getMessage().contains('do not match'));
            }
            ChequeService.submitForManager(chq.Name, 100, 100, 'Payee', TestDataFactory.reload(dep.Id).Account_Number__c);
            System.assertEquals(1, [SELECT COUNT() FROM Cheque__c WHERE Status__c = 'Deposited']);
        }
        Id chqId = [SELECT Id FROM Cheque__c WHERE Status__c = 'Deposited' LIMIT 1].Id;
        System.runAs(emp) {
            try {
                StaffApprovalController.decide(chqId, 'approve', null);
                System.assert(false, 'employee cannot clear');
            } catch (Exception e) {
                System.assert(true);
            }
        }
        System.runAs(mgr) {
            StaffApprovalController.decide(chqId, 'approve', null);
            System.assertEquals('Cleared', [SELECT Status__c FROM Cheque__c WHERE Id = :chqId].Status__c);
        }
        Test.stopTest();
        System.assertEquals(100, TestDataFactory.balance(dep.Id));
    }

    @IsTest
    static void applicationRejectNeedsReason() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Applicant');
        Account_Application__c app = new Account_Application__c(Customer__c = c.Id, Branch__c = br.Id, Account_Type__c = 'Savings',
            Status__c = 'Submitted', Declaration_Accepted__c = true);
        insert app;
        User mgr = TestDataFactory.staffUser('SmartBank_Manager');
        Test.startTest();
        System.runAs(mgr) {
            try {
                StaffApprovalController.decide(app.Id, 'reject', null);
                System.assert(false, 'reason is required');
            } catch (Exception e) {
                System.assert(true);
            }
            StaffApprovalController.decide(app.Id, 'reject', 'KYC incomplete');
        }
        Test.stopTest();
        System.assertEquals('Rejected', [SELECT Status__c FROM Account_Application__c WHERE Id = :app.Id].Status__c);
    }

    @IsTest
    static void kycUploadAndVerifyAlertsManagers() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Kyc');
        insert new Account_Application__c(Customer__c = c.Id, Branch__c = br.Id, Account_Type__c = 'Savings', Status__c = 'Submitted', Declaration_Accepted__c = true);
        KYC_Document__c doc = KYCService.submitWithFile(c.Id, 'Identity Proof', 'XXXX1234', 'id.pdf', EncodingUtil.base64Encode(Blob.valueOf('dummy')));
        System.assertEquals(1, [SELECT COUNT() FROM ContentDocumentLink WHERE LinkedEntityId = :doc.Id]);
        try {
            KYCService.submitWithFile(c.Id, 'Identity Proof', null, 'id.exe', EncodingUtil.base64Encode(Blob.valueOf('x')));
            System.assert(false, 'bad extension must fail');
        } catch (BankingException e) {
            System.assert(e.getMessage().contains('PDF'));
        }
        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        Test.startTest();
        System.runAs(emp) {
            List<StaffApprovalController.QueueItem> q = StaffApprovalController.getQueue();
            Boolean found = false;
            for (StaffApprovalController.QueueItem i : q) {
                if (i.recordId == doc.Id) { found = true; }
                if (i.requestType == 'Account application') { System.assertEquals(false, i.canQuickDecide); }
            }
            System.assert(found, 'KYC document must be in the queue');
            StaffApprovalController.decide(doc.Id, 'approve', null);
        }
        Test.stopTest();
        System.assertEquals('Verified', [SELECT Status__c FROM KYC_Document__c WHERE Id = :doc.Id].Status__c);
    }

    @IsTest
    static void alertNeverThrows() {
        StaffAlertService.notifyStaff('Test', 'Body', null, false);
        System.assert(true);
    }
}
