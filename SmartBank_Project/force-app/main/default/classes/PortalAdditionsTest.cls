@IsTest
private class PortalAdditionsTest {

    private static Contact cust;
    private static Bank_Account__c acc;

    private static void setup(Decimal balance) {
        Bank_Branch__c br = TestDataFactory.branch();
        cust = TestDataFactory.customer('Portal');
        acc = TestDataFactory.account(cust.Id, br.Id, balance);
        CustomerContext.contactIdOverride = cust.Id;
    }

    @IsTest
    static void loanApplyValidatesAndCreates() {
        setup(1000);
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        Id loanId = LoanController.applyForLoan(acc.Id, 'Personal', 100000, 12);
        Loan__c l = [SELECT Status__c, EMI_Amount__c, Annual_Interest_Rate__c FROM Loan__c WHERE Id = :loanId];
        System.assertEquals('Submitted', l.Status__c);
        System.assertEquals(12, l.Annual_Interest_Rate__c);
        System.assert(l.EMI_Amount__c > 0);
        System.assertEquals(1, LoanController.getMyLoans().size());
        System.assertEquals(12, LoanController.getSchedule(loanId).size());
        Map<String, Object> q = LoanController.previewEmi('Home', 500000, 60);
        System.assertEquals(8.5, (Decimal) q.get('rate'));
        }
    }

    @IsTest
    static void loanApplyRejectsBadInput() {
        setup(1000);
        try {
            LoanController.applyForLoan(acc.Id, 'Personal', 5, 12);
            System.assert(false, 'amount below minimum must fail');
        } catch (Exception e) {
            System.assert(String.isNotBlank(e.getMessage()));
        }
        try {
            LoanController.applyForLoan(acc.Id, 'Bogus', 50000, 12);
            System.assert(false, 'bad type must fail');
        } catch (Exception e) {
            System.assert(String.isNotBlank(e.getMessage()));
        }
        try {
            LoanController.applyForLoan(acc.Id, 'Personal', 50000, 2);
            System.assert(false, 'short tenure must fail');
        } catch (Exception e) {
            System.assert(String.isNotBlank(e.getMessage()));
        }
    }

    @IsTest
    static void chequeBookRequestIssueAndStop() {
        setup(1000);
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        Id bookId = ChequeController.requestChequeBook(acc.Id, 10);
        try {
            ChequeController.requestChequeBook(acc.Id, 10);
            System.assert(false, 'duplicate pending request must fail');
        } catch (Exception e) {
            System.assert(String.isNotBlank(e.getMessage()));
        }
        update new Cheque_Book__c(Id = bookId, Status__c = 'Approved');
        System.assertEquals(10, StaffOperationsController.issueChequeBook(bookId));
        System.assertEquals(10, [SELECT COUNT() FROM Cheque__c WHERE Cheque_Book__c = :bookId]);
        System.assertEquals('Issued', [SELECT Status__c FROM Cheque_Book__c WHERE Id = :bookId].Status__c);
        List<ChequeController.ChequeView> views = ChequeController.getMyCheques();
        System.assertEquals(10, views.size());
        ChequeController.stopCheque(views[0].id, 'Lost');
        System.assertEquals('Stopped', [SELECT Status__c FROM Cheque__c WHERE Id = :views[0].id].Status__c);
        System.assertEquals(1, ChequeController.getMyChequeBooks().size());
        }
    }

    @IsTest
    static void chequeBookIssueNeedsPermission() {
        setup(1000);
        Id bookId = ChequeController.requestChequeBook(acc.Id, 10);
        System.runAs(TestDataFactory.plainUser()) {
            try {
                StaffOperationsController.issueChequeBook(bookId);
                System.assert(false, 'must be refused');
            } catch (Exception e) {
                System.assert(String.isNotBlank(e.getMessage()));
            }
        }
    }

    @IsTest
    static void stopChequeRefusesOtherCustomer() {
        setup(1000);
        Id bookId = ChequeController.requestChequeBook(acc.Id, 10);
        update new Cheque_Book__c(Id = bookId, Status__c = 'Approved');
        System.runAs(TestDataFactory.staffUser('SmartBank_Employee')) {
            StaffOperationsController.issueChequeBook(bookId);
        }
        Id chequeId = [SELECT Id FROM Cheque__c WHERE Cheque_Book__c = :bookId LIMIT 1].Id;
        Contact other = TestDataFactory.customer('Other');
        try {
            ChequeService.customerStop(other.Id, chequeId, 'x');
            System.assert(false, 'ownership must be enforced');
        } catch (Exception e) {
            System.assert(String.isNotBlank(e.getMessage()));
        }
    }

    @IsTest
    static void depositsPreviewOpenAndList() {
        setup(50000);
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        Map<String, Object> q = DepositController.preview('FD', 10000, 12);
        System.assert((Decimal) q.get('maturityAmount') > 10000);
        DepositController.openFixedDeposit(acc.Id, 10000, 12, 'KEY-FD-1');
        DepositController.openRecurringDeposit(acc.Id, 1000, 12);
        List<DepositController.DepositView> list1 = DepositController.getMyDeposits();
        System.assertEquals(2, list1.size());
        System.assert(TestDataFactory.balance(acc.Id) <= 40000, 'FD principal must be debited');
        }
    }

    @IsTest
    static void cardLifecycle() {
        setup(1000);
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        Id cardId = CardController.requestCard(acc.Id);
        List<CardController.CardView> cards = CardController.getMyCards();
        System.assertEquals(1, cards.size());
        System.assert(cards[0].maskedNumber.startsWith('XXXX'));
        System.assertEquals('Requested', cards[0].status);
        update new Bank_Card__c(Id = cardId, Status__c = 'Issued');   // staff issues the requested card
        CardController.activateCard(cardId);
        System.assertEquals('Active', [SELECT Status__c FROM Bank_Card__c WHERE Id = :cardId].Status__c);
        CardController.blockCard(cardId, 'Lost');
        System.assertEquals('Blocked', [SELECT Status__c FROM Bank_Card__c WHERE Id = :cardId].Status__c);
        }
    }

    @IsTest
    static void billPaymentAndList() {
        setup(5000);
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        BillPaymentController.BillView v = BillPaymentController.payBill(acc.Id, 'Electricity', 'City Power', 'C-1001', 250, 'BILL-KEY-1');
        System.assertEquals(250, v.amount);
        System.assertEquals(1, BillPaymentController.getMyBillPayments().size());
        System.assertEquals(4750, TestDataFactory.balance(acc.Id));
        }
    }

    @IsTest
    static void statementCsvAndPdf() {
        setup(1000);
        TestDataFactory.fund(acc.Id, 500);
        StatementExportService.ExportFile csv = StatementExportController.exportStatement(acc.Id, null, null, 'csv');
        System.assert(csv.fileName.endsWith('.csv'));
        String text = EncodingUtil.base64Decode(csv.base64).toString();
        System.assert(text.contains('Date,Reference,Type,Details,Debit,Credit,Balance'));
        System.assert(csv.rowCount >= 2);
        StatementExportService.ExportFile pdf = StatementExportController.exportStatement(acc.Id, Date.today().addDays(-1), Date.today().addDays(1), 'PDF');
        System.assertEquals('application/pdf', pdf.mimeType);
        System.assert(String.isNotBlank(pdf.base64));
        System.assert([SELECT COUNT() FROM Audit_Log__c WHERE Action__c = 'STATEMENT_EXPORTED'] >= 2);
    }

    @IsTest
    static void statementExportRejectsBadFormatAndOtherAccount() {
        setup(1000);
        try {
            StatementExportController.exportStatement(acc.Id, null, null, 'DOC');
            System.assert(false);
        } catch (Exception e) {
            System.assert(String.isNotBlank(e.getMessage()));
        }
        Contact other = TestDataFactory.customer('Intruder');
        CustomerContext.contactIdOverride = other.Id;
        try {
            StatementExportController.exportStatement(acc.Id, null, null, 'CSV');
            System.assert(false, 'must not export another customer statement');
        } catch (Exception e) {
            System.assert(String.isNotBlank(e.getMessage()));
        }
    }

    @IsTest
    static void csvNeutralisesFormulas() {
        Bank_Account__c a = new Bank_Account__c(Account_Number__c = '1234567890', Account_Type__c = 'Savings', Ledger_Balance__c = 0);
        StatementService.StatementRow r = new StatementService.StatementRow();
        r.narrative = '=HYPERLINK("x")';
        String out = StatementExportService.toCsv(new List<StatementService.StatementRow>{ r }, 'XXXX7890', a, 'p');
        System.assert(out.contains('"\'=HYPERLINK'));
    }

    @IsTest
    static void notificationsListAndMarkRead() {
        setup(0);
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        Notification__c n = NotificationService.build(cust.Id, 'Hello', 'Body', 'In-App', null, 'T-1');
        n.Status__c = 'Delivered';
        insert n;
        System.assertEquals(1, NotificationController.getMyNotifications().size());
        NotificationController.markAllRead();
        System.assertEquals(true, [SELECT Is_Read__c FROM Notification__c WHERE Id = :n.Id].Is_Read__c);
        }
    }

    @IsTest
    static void invocableQueuesNotification() {
        setup(0);
        NotificationInvocable.Input i = new NotificationInvocable.Input();
        i.customerId = cust.Id;
        i.subject = 'Flow subject';
        i.body = 'Flow body';
        i.deliveryKey = 'FLOW-1';
        Test.startTest();
        NotificationInvocable.queue(new List<NotificationInvocable.Input>{ i });
        Test.stopTest();
        System.assertEquals(1, [SELECT COUNT() FROM Notification__c WHERE Delivery_Key__c = 'FLOW-1']);
    }

    @IsTest
    static void opsMetricsReturn() {
        setup(1000);
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        OpsDashboardController.Metrics m = OpsDashboardController.getMetrics();
        System.assertNotEquals(null, m.generatedAt);
        System.assert(!m.accountsByStatus.isEmpty());
        }
    }
}
