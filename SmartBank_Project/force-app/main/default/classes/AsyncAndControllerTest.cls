@IsTest
private class AsyncAndControllerTest {

    // ---------------------------------------------------------------- batch / queueable / scheduler
    @IsTest
    static void reconciliationFindsSeededInconsistencyAndIsRepeatable() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Ra');
        Bank_Account__c good = TestDataFactory.account(c.Id, br.Id, 100);
        Bank_Account__c bad = TestDataFactory.account(c.Id, br.Id, 200);

        FinancialContext.balanceWriteAllowed = true;
        try {
            update new Bank_Account__c(Id = bad.Id, Ledger_Balance__c = 250, Available_Balance__c = 250);
        } finally {
            FinancialContext.balanceWriteAllowed = false;
        }

        Test.startTest();
        Database.executeBatch(new DailyLedgerReconciliationBatch(), 200);
        Test.stopTest();

        List<Reconciliation_Exception__c> ex = [SELECT Bank_Account__c, Expected_Balance__c, Actual_Balance__c, Difference__c FROM Reconciliation_Exception__c];
        Assert.areEqual(1, ex.size());
        Assert.areEqual(bad.Id, ex[0].Bank_Account__c);
        Assert.areEqual(200, ex[0].Expected_Balance__c);
        Assert.areEqual(50, ex[0].Difference__c);
        Assert.areEqual(1, [SELECT COUNT() FROM Async_Job_Log__c WHERE Job_Type__c = 'DailyLedgerReconciliationBatch']);

        // re-running the same day refreshes the same exception instead of duplicating it
        Assert.areEqual(1, ReconciliationService.reconcile([SELECT Id, Ledger_Balance__c FROM Bank_Account__c WHERE Id = :bad.Id], Date.today()));
        Assert.areEqual(1, [SELECT COUNT() FROM Reconciliation_Exception__c]);
        // posted history is never altered by reconciliation
        Assert.areEqual(1, [SELECT COUNT() FROM Ledger_Entry__c WHERE Bank_Account__c = :bad.Id]);
    }

    @IsTest
    static void dormantBatchFlagsButDoesNotFreeze() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Sa');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 10);
        BankingPolicyService.overrides.put('DORMANCY_DAYS', -1);
        Test.startTest();
        Database.executeBatch(new DormantAccountReviewBatch(), 200);
        Test.stopTest();
        Bank_Account__c after = [SELECT Status__c, Dormancy_Review_Flag__c FROM Bank_Account__c WHERE Id = :a.Id];
        Assert.isTrue(after.Dormancy_Review_Flag__c);
        Assert.areEqual('Active', after.Status__c);
    }

    @IsTest
    static void depositMaturityBatchMovesToReview() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Ta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        Fixed_Deposit__c fd = new Fixed_Deposit__c(Customer__c = c.Id, Source_Account__c = a.Id, Principal_Amount__c = 1000,
            Annual_Interest_Rate__c = 6, Tenure_Months__c = 3, Start_Date__c = Date.today().addDays(-100),
            Maturity_Date__c = Date.today().addDays(-1), Maturity_Amount__c = 1015, Status__c = 'Active');
        insert fd;
        Test.startTest();
        Database.executeBatch(new DepositMaturityBatch('Fixed_Deposit__c'), 200);
        Test.stopTest();
        Assert.areEqual('Maturity Review', [SELECT Status__c FROM Fixed_Deposit__c WHERE Id = :fd.Id].Status__c);
        String reviewKey = 'MAT-REVIEW:' + fd.Id;
        Assert.areEqual(1, [SELECT COUNT() FROM Notification__c WHERE Delivery_Key__c = :reviewKey]);
        try {
            new DepositMaturityBatch('Contact');
            Assert.fail('Only deposit objects are allowed');
        } catch (BankingException e) {
            Assert.isNotNull(e.getMessage());
        }
    }

    @IsTest
    static void loanDueBatchMarksOverdueAndDeduplicatesReminders() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Ua');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        Loan__c loan = new Loan__c(Customer__c = c.Id, Bank_Account__c = a.Id, Loan_Type__c = 'Personal', Status__c = 'Disbursed',
            Principal_Amount__c = 1000, Annual_Interest_Rate__c = 10, Tenure_Months__c = 6, EMI_Amount__c = 200,
            Outstanding_Amount__c = 1200, Next_Due_Date__c = Date.today().addDays(-2));
        insert loan;
        Test.startTest();
        Database.executeBatch(new LoanDueReviewBatch(), 200);
        Test.stopTest();
        // a second run for the same due date must not create another reminder (unique delivery key)
        new LoanDueReviewBatch().execute(null, [SELECT Id, Name, Customer__c, Next_Due_Date__c, EMI_Amount__c, Is_Overdue__c FROM Loan__c]);
        Assert.isTrue([SELECT Is_Overdue__c FROM Loan__c WHERE Id = :loan.Id].Is_Overdue__c);
        Assert.areEqual(1, [SELECT COUNT() FROM Notification__c WHERE Related_Record_Id__c = :String.valueOf(loan.Id)]);
    }

    @IsTest
    static void notificationDeliveryHandlesInAppAndEmail() {
        Contact c = TestDataFactory.customer('Va');
        insert new List<Notification__c>{
            NotificationService.build(c.Id, 'In app', 'body', 'In-App', null, 'K1'),
            NotificationService.build(c.Id, 'Email', 'body', 'Email', null, 'K2')
        };
        Test.startTest();
        System.enqueueJob(new NotificationDeliveryQueueable());
        Test.stopTest();
        Assert.areEqual('Delivered', [SELECT Status__c FROM Notification__c WHERE Delivery_Key__c = 'K1'].Status__c);
        Notification__c email = [SELECT Status__c, Attempts__c FROM Notification__c WHERE Delivery_Key__c = 'K2'];
        Assert.isTrue(new Set<String>{ 'Delivered', 'Failed' }.contains(email.Status__c));
        Assert.areEqual(1, email.Attempts__c);
    }

    @IsTest
    static void duplicateNotificationKeysAreSuppressed() {
        Contact c = TestDataFactory.customer('Wa');
        NotificationService.queue(new List<Notification__c>{
            NotificationService.build(c.Id, 'A', 'b', 'In-App', null, 'DUP'),
            NotificationService.build(c.Id, 'A', 'b', 'In-App', null, 'DUP')
        });
        NotificationService.queue(new List<Notification__c>{ NotificationService.build(c.Id, 'A', 'b', 'In-App', null, 'DUP') });
        Assert.areEqual(1, [SELECT COUNT() FROM Notification__c WHERE Delivery_Key__c = 'DUP']);
    }

    @IsTest
    static void schedulersCanBeScheduled() {
        // Not wrapped in Test.startTest/stopTest: a test may start only one batch, and the schedulers start several.
        String dailyId = DailyBankingScheduler.scheduleDaily();
        String monthlyId = MonthlyBankingScheduler.scheduleMonthly();
        List<String> jobIds = new List<String>{ dailyId, monthlyId };
        Assert.areEqual(2, [SELECT COUNT() FROM CronTrigger WHERE Id IN :jobIds]);
    }

    // ---------------------------------------------------------------- controllers: customer isolation
    @IsTest
    static void customersOnlySeeTheirOwnAccountsAndStatements() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Xa');
        Contact b = TestDataFactory.customer('Ya');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 500);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 900);

        CustomerContext.contactIdOverride = a.Id;
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        List<SmartBankAccountController.AccountView> mine = SmartBankAccountController.getMyAccounts();
        Assert.areEqual(1, mine.size());
        Assert.areEqual(accA.Id, mine[0].id);
        Assert.areEqual('XXXXXXXX' + accA.Account_Number__c.right(4), mine[0].maskedNumber);

        try {
            TransactionController.getTransactions(accB.Id, null, null, null, null, 10, 0);
            Assert.fail('Cross-customer statement access must fail');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('not available'));
        }

        TransactionController.TransferInput inVar = new TransactionController.TransferInput();
        inVar.fromAccountId = accB.Id;
        inVar.mode = 'INTERNAL';
        inVar.toAccountNumber = accA.Account_Number__c;
        inVar.amount = 10;
        inVar.idempotencyKey = 'iso1';
        try {
            TransactionController.submitTransfer(inVar);
            Assert.fail('Cannot transfer from another customer account');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('not available'));
        }
        Assert.areEqual(900, TestDataFactory.balance(accB.Id));

        try {
            SmartBankAccountController.setDefaultAccount(accB.Id);
            Assert.fail('Cannot change default on another customer account');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e.getMessage());
        }
        }
    }

    @IsTest
    static void transferThroughControllerReturnsReceipt() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Xa');
        Contact b = TestDataFactory.customer('Ya');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 500);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 0);
        CustomerContext.contactIdOverride = a.Id;
        TransactionController.TransferInput inVar = new TransactionController.TransferInput();
        inVar.fromAccountId = accA.Id;
        inVar.mode = 'INTERNAL';
        inVar.toAccountNumber = accB.Account_Number__c;
        inVar.amount = 120.50;
        inVar.idempotencyKey = 'ctl1';
        TransactionController.TransferReceipt r = TransactionController.submitTransfer(inVar);
        Assert.areEqual('Posted', r.status);
        Assert.isNotNull(r.reference);
        List<StatementService.StatementRow> rows = TransactionController.getTransactions(accA.Id, null, null, null, null, 10, 0);
        Assert.areEqual(2, rows.size());
    }

    @IsTest
    static void userWithoutCustomerProfileIsRejected() {
        try {
            SmartBankAccountController.getMyAccounts();
            Assert.fail('Internal user without a Contact has no customer profile');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('customer profile'));
        }
    }

    @IsTest
    static void applicationAndBeneficiaryAndKycControllers() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Za');
        CustomerContext.contactIdOverride = a.Id;
        System.runAs(TestDataFactory.staffUser('SmartBank_Admin')) {
        Assert.areEqual(1, AccountApplicationController.getBranches().size());
        Id appId = AccountApplicationController.submitApplication('Savings', br.Id, 'N', 'Mother', true);
        Assert.isNotNull(appId);
        Assert.areEqual(1, AccountApplicationController.getMyApplications().size());
        Id benId = BeneficiaryController.addBeneficiary('Vendor', 'Bank', '123456789012', 'ABCD0123456', 'UPI');
        Assert.areEqual(1, BeneficiaryController.getMyBeneficiaries().size());
        BeneficiaryController.deactivateBeneficiary(benId);
        Assert.areEqual(0, BeneficiaryController.getMyBeneficiaries().size());
        KYCController.submitKyc('Address Proof', 'XXXX9999');
        Assert.areEqual(1, KYCController.getMyKycDocuments().size());
        try {
            AccountApplicationController.submitApplication('Savings', br.Id, 'N', 'Mother', true);
            Assert.fail('Duplicate open application');
        } catch (AuraHandledException e) {
            Assert.isTrue(e.getMessage().contains('open'));
        }
        }
    }

    @IsTest
    static void staffControllerPostsCashAndReversals() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Ab');
        Bank_Account__c acc = TestDataFactory.account(a.Id, br.Id, 0);
        System.runAs(TestDataFactory.staffUser('SmartBank_Manager')) {
            TransactionController.TransferReceipt r = StaffOperationsController.cashDeposit(acc.Account_Number__c, 1000, 'slip', 'sc1');
            Assert.areEqual('Posted', r.status);
            TransactionController.TransferReceipt rev = StaffOperationsController.reverseTransaction(r.reference, 'posted in error');
            Assert.areEqual('Posted', rev.status);
            try {
                StaffOperationsController.cashDeposit('000000000000', 10, 'x', 'sc2');
                Assert.fail('Unknown account');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('not found'));
            }
        }
        Assert.areEqual(0, TestDataFactory.balance(acc.Id));
    }
}
