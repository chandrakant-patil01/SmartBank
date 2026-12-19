@IsTest
private class BankingServicesTest {

    // ---------------------------------------------------------------- cash operations
    @IsTest
    static void cashDepositAndWithdrawalByEmployee() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Eps');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        System.runAs(emp) {
            TransactionService.Result d = CashOperationService.deposit(a.Id, 5000, 'slip-1', 'cd1');
            Assert.areEqual('Posted', d.status);
            CashOperationService.withdraw(a.Id, 1200, 'slip-2', 'cw1');
            try {
                CashOperationService.withdraw(a.Id, 60000, 'big', 'cw2');
                Assert.fail('Expected demo limit failure');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('limit'));
            }
            TransactionService.Result again = CashOperationService.deposit(a.Id, 5000, 'slip-1', 'cd1');
            Assert.isTrue(again.duplicate);
        }
        Assert.areEqual(3800, TestDataFactory.balance(a.Id));
    }

    @IsTest
    static void cashOperationsNeedPermission() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Eps');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        System.runAs(TestDataFactory.plainUser()) {
            try {
                CashOperationService.deposit(a.Id, 10, 'r', 'np1');
                Assert.fail('Expected permission failure');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('permission'));
            }
        }
    }

    // ---------------------------------------------------------------- loans
    @IsTest
    static void emiAndScheduleAreCorrect() {
        Assert.areEqual(8884.88, LoanService.calculateEmi(100000, 12, 12));
        Assert.areEqual(1000, LoanService.calculateEmi(12000, 0, 12));
        List<LoanService.Installment> rows = LoanService.buildSchedule(100000, 12, 12, Date.today());
        Assert.areEqual(12, rows.size());
        Assert.areEqual(0, rows[11].closingBalance);
        Decimal principalSum = 0;
        for (LoanService.Installment i : rows) {
            principalSum += i.principalPart;
        }
        Assert.areEqual(100000, principalSum);
    }

    @IsTest
    static void loanApprovalDisbursementAndRepayment() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Zeta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        Loan__c loan = new Loan__c(Customer__c = c.Id, Bank_Account__c = a.Id, Loan_Type__c = 'Personal', Status__c = 'Under Review',
            Principal_Amount__c = 100000, Annual_Interest_Rate__c = 12, Tenure_Months__c = 12);
        insert loan;

        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        User mgr = TestDataFactory.staffUser('SmartBank_Manager');
        System.runAs(emp) {
            loan.Status__c = 'Approved';
            Assert.isTrue(Database.update(loan, false).isSuccess(), 'Employee can approve small loans');
        }
        loan = [SELECT Id, EMI_Amount__c, Status__c FROM Loan__c WHERE Id = :loan.Id];
        Assert.areEqual(8884.88, loan.EMI_Amount__c);

        System.runAs(mgr) {
            LoanService.disburse(loan.Id);
            Assert.areEqual(100000, TestDataFactory.balance(a.Id));
            Loan__c l2 = [SELECT Status__c, Outstanding_Amount__c FROM Loan__c WHERE Id = :loan.Id];
            Assert.areEqual('Disbursed', l2.Status__c);
            Assert.areEqual(8884.88 * 12, l2.Outstanding_Amount__c);

            LoanService.repayNextEmi(loan.Id, c.Id);
            Assert.areEqual(100000 - 8884.88, TestDataFactory.balance(a.Id));
            Assert.areEqual(1, [SELECT Paid_Installments__c FROM Loan__c WHERE Id = :loan.Id].Paid_Installments__c);

            try {
                LoanService.repayNextEmi(loan.Id, TestDataFactory.customer('Intruder').Id);
                Assert.fail('Another customer cannot repay');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('not available'));
            }
        }
    }

    @IsTest
    static void largeLoanNeedsManagerApproval() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Zeta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        Loan__c loan = new Loan__c(Customer__c = c.Id, Bank_Account__c = a.Id, Loan_Type__c = 'Home', Status__c = 'Under Review',
            Principal_Amount__c = 600000, Annual_Interest_Rate__c = 9, Tenure_Months__c = 60);
        insert loan;
        System.runAs(TestDataFactory.staffUser('SmartBank_Employee')) {
            loan.Status__c = 'Approved';
            Assert.isFalse(Database.update(loan, false).isSuccess());
        }
        System.runAs(TestDataFactory.staffUser('SmartBank_Manager')) {
            loan.Status__c = 'Approved';
            Assert.isTrue(Database.update(loan, false).isSuccess());
        }
    }

    // ---------------------------------------------------------------- deposits
    @IsTest
    static void depositMathAndFixedDepositOpening() {
        Assert.areEqual(108243.22, DepositProductService.fdMaturityAmount(100000, 8, 12));
        Assert.areEqual(12000, DepositProductService.rdMaturityAmount(1000, 0, 12));
        try {
            DepositProductService.fdMaturityAmount(1000, 8, 10);
            Assert.fail('Tenure must be a multiple of 3');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('multiple of 3'));
        }
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Eta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 50000);
        Fixed_Deposit__c fd = DepositProductService.openFixedDeposit(c.Id, a.Id, 10000, 12, 'fd-1');
        Assert.areEqual(40000, TestDataFactory.balance(a.Id));
        Fixed_Deposit__c again = DepositProductService.openFixedDeposit(c.Id, a.Id, 10000, 12, 'fd-1');
        Assert.areEqual(fd.Id, again.Id, 'Duplicate request returns the same FD');
        Assert.areEqual(1, [SELECT COUNT() FROM Fixed_Deposit__c]);
        Assert.areEqual(40000, TestDataFactory.balance(a.Id));
    }

    @IsTest
    static void recurringDepositInstallments() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Eta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 5000);
        Recurring_Deposit__c rd = DepositProductService.openRecurringDeposit(c.Id, a.Id, 1000, 12);
        DepositProductService.payRdInstallment(rd.Id, c.Id);
        Assert.areEqual(4000, TestDataFactory.balance(a.Id));
        Assert.areEqual(1, [SELECT Installments_Paid__c FROM Recurring_Deposit__c WHERE Id = :rd.Id].Installments_Paid__c);
    }

    @IsTest
    static void maturityProcessingHappensOnce() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Eta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        Fixed_Deposit__c fd = new Fixed_Deposit__c(Customer__c = c.Id, Source_Account__c = a.Id, Principal_Amount__c = 1000,
            Annual_Interest_Rate__c = 6, Tenure_Months__c = 3, Start_Date__c = Date.today().addDays(-100),
            Maturity_Date__c = Date.today().addDays(-1), Maturity_Amount__c = 1015, Status__c = 'Active');
        insert fd;
        System.runAs(TestDataFactory.staffUser('SmartBank_Employee')) {
            DepositProductService.processMaturity(fd.Id);
            Assert.areEqual(1015, TestDataFactory.balance(a.Id));
            Assert.areEqual('Matured', [SELECT Status__c FROM Fixed_Deposit__c WHERE Id = :fd.Id].Status__c);
            try {
                DepositProductService.processMaturity(fd.Id);
                Assert.fail('Duplicate maturity must be rejected');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('not eligible'));
            }
        }
        Assert.areEqual(1015, TestDataFactory.balance(a.Id));
        fd = [SELECT Id FROM Fixed_Deposit__c WHERE Id = :fd.Id];
        Assert.isFalse(Database.update(new Fixed_Deposit__c(Id = fd.Id, Status__c = 'Active'), false).isSuccess(), 'Matured is terminal');
    }

    // ---------------------------------------------------------------- cheques
    @IsTest
    static void chequeLifecycleClearsOnceAndStoppedChequeCannotClear() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact drawer = TestDataFactory.customer('Drawer');
        Contact payee = TestDataFactory.customer('Payee');
        Bank_Account__c da = TestDataFactory.account(drawer.Id, br.Id, 1000);
        Bank_Account__c pa = TestDataFactory.account(payee.Id, br.Id, 0);
        Cheque__c chq = new Cheque__c(Bank_Account__c = da.Id, Customer__c = drawer.Id, Cheque_Number__c = '000101', Amount__c = 400, Status__c = 'Issued');
        insert chq;
        Cheque__c stopped = new Cheque__c(Bank_Account__c = da.Id, Customer__c = drawer.Id, Cheque_Number__c = '000102', Amount__c = 100, Status__c = 'Issued');
        insert stopped;

        System.runAs(TestDataFactory.staffUser('SmartBank_Employee')) {
            ChequeService.deposit(chq.Id, pa.Id);
            try {
                ChequeService.clear(chq.Id);
                Assert.fail('Must be under clearing first');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('under clearing'));
            }
            ChequeService.sendForClearing(chq.Id);
            ChequeService.clear(chq.Id);
            Assert.areEqual(600, TestDataFactory.balance(da.Id));
            Assert.areEqual(400, TestDataFactory.balance(pa.Id));
            try {
                ChequeService.clear(chq.Id);
                Assert.fail('Duplicate clearing must be rejected');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('under clearing'));
            }
            ChequeService.stopPayment(stopped.Id, 'Lost cheque');
            try {
                ChequeService.sendForClearing(stopped.Id);
                Assert.fail('Stopped cheque cannot proceed');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage());
            }
        }
        Assert.areEqual(600, TestDataFactory.balance(da.Id));
    }

    // ---------------------------------------------------------------- cards, bills, beneficiaries, kyc
    @IsTest
    static void cardLifecycleStoresOnlyLastFour() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Theta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        Bank_Card__c card = CardService.requestCard(c.Id, a.Id);
        card = [SELECT Card_Last4__c, Status__c, Expiry_Month_Year__c FROM Bank_Card__c WHERE Id = :card.Id];
        Assert.areEqual(4, card.Card_Last4__c.length());
        Assert.areEqual('Requested', card.Status__c);
        update new Bank_Card__c(Id = card.Id, Status__c = 'Issued');
        CardService.activate(c.Id, card.Id);
        CardService.block(c.Id, card.Id, 'Lost');
        Assert.areEqual('Blocked', [SELECT Status__c FROM Bank_Card__c WHERE Id = :card.Id].Status__c);
        Bank_Card__c replacement = CardService.replace(c.Id, card.Id, 'Lost');
        Assert.areEqual('Replaced', [SELECT Status__c FROM Bank_Card__c WHERE Id = :card.Id].Status__c);
        Assert.areNotEqual(card.Id, replacement.Id);
        try {
            CardService.activate(TestDataFactory.customer('Other').Id, card.Id);
            Assert.fail('Ownership is enforced');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('not available'));
        }
    }

    @IsTest
    static void billPaymentIsSimulatedAndIdempotent() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Iota');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 2000);
        Bill_Payment__c bp = BillPaymentService.pay(c.Id, a.Id, 'Electricity', 'State Power', 'CN-1', 750, 'bill-1');
        Bill_Payment__c again = BillPaymentService.pay(c.Id, a.Id, 'Electricity', 'State Power', 'CN-1', 750, 'bill-1');
        Assert.areEqual(bp.Id, again.Id);
        Assert.areEqual(1250, TestDataFactory.balance(a.Id));
        Assert.areEqual(1, [SELECT COUNT() FROM Bill_Payment__c]);
        try {
            BillPaymentService.pay(c.Id, a.Id, 'Gambling', 'X', 'Y', 1, 'bill-2');
            Assert.fail('Invalid category');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('category'));
        }
    }

    @IsTest
    static void beneficiaryValidation() {
        Contact c = TestDataFactory.customer('Kappa');
        try {
            BeneficiaryService.add(c.Id, 'V', 'Bank', '123', 'ABCD0123456', 'NEFT');
            Assert.fail('Bad account');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('account number'));
        }
        try {
            BeneficiaryService.add(c.Id, 'V', 'Bank', '123456789012', 'BAD', 'NEFT');
            Assert.fail('Bad IFSC');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('IFSC'));
        }
        BeneficiaryService.add(c.Id, 'V', 'Bank', '123456789012', 'ABCD0123456', 'NEFT');
        try {
            BeneficiaryService.add(c.Id, 'V2', 'Bank', '123456789012', 'ABCD0123456', 'NEFT');
            Assert.fail('Duplicate');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('already exists'));
        }
    }

    @IsTest
    static void kycSubmissionAcceptsOnlyMaskedReferences() {
        Contact c = TestDataFactory.customer('Lambda');
        KYC_Document__c ok = KYCService.submit(c.Id, 'Identity Proof', 'XXXX1234');
        Assert.areEqual('Pending', [SELECT Status__c FROM KYC_Document__c WHERE Id = :ok.Id].Status__c);
        try {
            KYCService.submit(c.Id, 'Identity Proof', 'ABCDE1234F');
            Assert.fail('Full identifiers are rejected');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('masked'));
        }
        System.runAs(TestDataFactory.staffUser('SmartBank_Employee')) {
            KYCService.review(ok.Id, 'Verified', 'Looks fine');
        }
        KYC_Document__c reviewed = [SELECT Status__c, Reviewer__c, Reviewed_Date__c FROM KYC_Document__c WHERE Id = :ok.Id];
        Assert.areEqual('Verified', reviewed.Status__c);
        Assert.isNotNull(reviewed.Reviewer__c);
    }

    @IsTest
    static void statementReturnsOnlyOwnedAccountRows() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Mu');
        Contact b = TestDataFactory.customer('Nu');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 500);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 700);
        List<StatementService.StatementRow> rows = StatementService.getRows(a.Id, accA.Id, null, null, null, null, 20, 0);
        Assert.areEqual(1, rows.size());
        Assert.areEqual(500, rows[0].credit);
        Assert.areEqual(500, rows[0].balanceAfter);
        try {
            StatementService.getRows(a.Id, accB.Id, null, null, null, null, 20, 0);
            Assert.fail('Cross-customer access must be rejected');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('not available'));
        }
        Assert.areEqual(1, StatementService.getRows(a.Id, accA.Id, Date.today().addDays(-1), Date.today(), 'Cash Deposit', 'Posted', 10, 0).size());
        Assert.areEqual(0, StatementService.getRows(a.Id, accA.Id, null, null, 'NEFT', null, 10, 0).size());
    }
}
