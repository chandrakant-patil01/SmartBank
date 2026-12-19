@IsTest
private class TransactionServiceTest {

    private static TransferService.TransferRequest internalRequest(Id fromId, String toNumber, Decimal amount, String key) {
        TransferService.TransferRequest r = new TransferService.TransferRequest();
        r.fromAccountId = fromId;
        r.mode = 'INTERNAL';
        r.toAccountNumber = toNumber;
        r.amount = amount;
        r.idempotencyKey = key;
        return r;
    }

    @IsTest
    static void internalTransferPostsBalancedLedgerAndNotifies() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Contact b = TestDataFactory.customer('Beta');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 10000);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 0);

        Test.startTest();
        TransactionService.Result r = TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 2500, 'k1'), 'Customer Portal');
        Test.stopTest();

        Assert.areEqual('Posted', r.status);
        Assert.isFalse(r.duplicate);
        Assert.areEqual(7500, TestDataFactory.balance(accA.Id));
        Assert.areEqual(2500, TestDataFactory.balance(accB.Id));

        Decimal debits = 0;
        Decimal credits = 0;
        for (Ledger_Entry__c e : [SELECT Entry_Type__c, Amount__c FROM Ledger_Entry__c WHERE Transaction__c = :r.transactionId]) {
            if (e.Entry_Type__c == 'Debit') { debits += e.Amount__c; } else { credits += e.Amount__c; }
        }
        Assert.areEqual(debits, credits, 'Ledger entries must balance');
        Assert.areEqual(2500, debits);

        List<Notification__c> notes = [SELECT Status__c FROM Notification__c WHERE Related_Record_Id__c = :String.valueOf(r.transactionId)];
        Assert.areEqual(2, notes.size());
        for (Notification__c n : notes) {
            Assert.areEqual('Delivered', n.Status__c, 'Delivery job runs after commit');
        }
    }

    @IsTest
    static void insufficientFundsIsRejectedWithoutPartialPosting() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Contact b = TestDataFactory.customer('Beta');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 100);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 0);
        try {
            TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 500, 'k2'), 'Customer Portal');
            Assert.fail('Expected insufficient funds');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('Insufficient'));
        }
        Assert.areEqual(100, TestDataFactory.balance(accA.Id));
        Assert.areEqual(0, TestDataFactory.balance(accB.Id));
        Assert.areEqual(0, [SELECT COUNT() FROM Transaction__c WHERE Transaction_Type__c = 'Internal Transfer']);
    }

    @IsTest
    static void duplicateRequestIsIdempotent() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Contact b = TestDataFactory.customer('Beta');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 1000);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 0);

        TransactionService.Result first = TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 300, 'same'), 'Customer Portal');
        TransactionService.Result second = TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 300, 'same'), 'Customer Portal');

        Assert.isTrue(second.duplicate);
        Assert.areEqual(first.transactionId, second.transactionId);
        Assert.areEqual(700, TestDataFactory.balance(accA.Id), 'Debited once only');
        Assert.areEqual(1, [SELECT COUNT() FROM Transaction__c WHERE Transaction_Type__c = 'Internal Transfer']);

        try {
            TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 301, 'same'), 'Customer Portal');
            Assert.fail('Same key with a different amount must be rejected');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('already used'));
        }
    }

    @IsTest
    static void customerCannotDebitAnotherCustomersAccount() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Contact b = TestDataFactory.customer('Beta');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 1000);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 0);
        try {
            TransferService.submit(b.Id, internalRequest(accA.Id, accB.Account_Number__c, 100, 'steal'), 'Customer Portal');
            Assert.fail('Expected rejection');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('not available'));
        }
        Assert.areEqual(1000, TestDataFactory.balance(accA.Id));
    }

    @IsTest
    static void inactiveOrUnknownDestinationIsRejected() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Contact b = TestDataFactory.customer('Beta');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 1000);
        Bank_Account__c frozen = new Bank_Account__c(Name = 'F', Customer__c = b.Id, Account_Type__c = 'Savings', Branch__c = br.Id, Status__c = 'Frozen');
        insert frozen;
        frozen = TestDataFactory.reload(frozen.Id);
        for (String target : new List<String>{ frozen.Account_Number__c, '999999999999' }) {
            try {
                TransferService.submit(a.Id, internalRequest(accA.Id, target, 10, 'k-' + target), 'Customer Portal');
                Assert.fail('Expected rejection');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('could not be verified'));
            }
        }
    }

    @IsTest
    static void limitsAreEnforced() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Contact b = TestDataFactory.customer('Beta');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 500000);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 0);
        try {
            TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 100001, 'big'), 'Customer Portal');
            Assert.fail('Expected per-transaction limit failure');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('limit'));
        }
        BankingPolicyService.overrides.put('DAILY_OUTFLOW_LIMIT', 150);
        TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 100, 'd1'), 'Customer Portal');
        try {
            TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 100, 'd2'), 'Customer Portal');
            Assert.fail('Expected daily limit failure');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('daily limit'));
        }
    }

    @IsTest
    static void neftSimulationChargesFeeAndBalances() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 10000);
        Beneficiary__c ben = BeneficiaryService.add(a.Id, 'Vendor', 'Other Bank', '123456789012', 'ABCD0123456', 'NEFT');
        Assert.areEqual('Active', [SELECT Status__c FROM Beneficiary__c WHERE Id = :ben.Id].Status__c);

        TransferService.TransferRequest r = new TransferService.TransferRequest();
        r.fromAccountId = accA.Id;
        r.mode = 'NEFT';
        r.beneficiaryId = ben.Id;
        r.amount = 1000;
        r.idempotencyKey = 'neft1';
        TransactionService.Result res = TransferService.submit(a.Id, r, 'Customer Portal');

        Assert.areEqual(8997.50, TestDataFactory.balance(accA.Id), 'amount + NEFT charge debited');
        List<Ledger_Entry__c> entries = [SELECT Entry_Type__c, Amount__c, GL_Code__c FROM Ledger_Entry__c WHERE Transaction__c = :res.transactionId];
        Assert.areEqual(4, entries.size());
        Decimal d = 0; Decimal c = 0;
        for (Ledger_Entry__c e : entries) {
            if (e.Entry_Type__c == 'Debit') { d += e.Amount__c; } else { c += e.Amount__c; }
        }
        Assert.areEqual(d, c);
    }

    @IsTest
    static void failedPostingLeavesNoTrace() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 1000);
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_CASH_WITHDRAWAL;
        h.idempotencyKey = 'bad-charge';
        h.fromAccountId = accA.Id;
        h.amount = 100;
        h.chargeAmount = -5;   // violates the Charge_Not_Negative validation rule -> DML failure -> rollback
        try {
            TransactionService.post(h, new List<LedgerService.Leg>{
                LedgerService.debit(accA.Id, 100, 'x'), LedgerService.creditGl(BankingConstants.GL_CASH, 100, 'x') });
            Assert.fail('Expected failure');
        } catch (BankingException e) {
            Assert.isNotNull(e.getMessage());
        }
        Assert.areEqual(1000, TestDataFactory.balance(accA.Id));
        Assert.areEqual(0, [SELECT COUNT() FROM Transaction__c WHERE Idempotency_Key__c = 'bad-charge']);
    }

    @IsTest
    static void unbalancedPostingIsRejected() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 1000);
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_CASH_WITHDRAWAL;
        h.idempotencyKey = 'unbalanced';
        h.amount = 100;
        try {
            TransactionService.post(h, new List<LedgerService.Leg>{
                LedgerService.debit(accA.Id, 100, 'x'), LedgerService.creditGl(BankingConstants.GL_CASH, 90, 'x') });
            Assert.fail('Expected unbalanced failure');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('not balanced'));
        }
    }

    @IsTest
    static void managerCanReverseAndReversalIsLinked() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Contact b = TestDataFactory.customer('Beta');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 1000);
        Bank_Account__c accB = TestDataFactory.account(b.Id, br.Id, 0);
        TransactionService.Result orig = TransferService.submit(a.Id, internalRequest(accA.Id, accB.Account_Number__c, 400, 'rv1'), 'Customer Portal');

        System.runAs(TestDataFactory.plainUser()) {
            try {
                TransactionService.reverse(orig.transactionId, 'no permission');
                Assert.fail('Reversal needs the custom permission');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('permission'));
            }
        }

        User mgr = TestDataFactory.staffUser('SmartBank_Manager');
        System.runAs(mgr) {
            TransactionService.Result rev = TransactionService.reverse(orig.transactionId, 'customer request');
            Assert.areEqual('Posted', rev.status);
            Transaction__c reversal = [SELECT Reversal_Of__c, Transaction_Type__c FROM Transaction__c WHERE Id = :rev.transactionId];
            Assert.areEqual(orig.transactionId, reversal.Reversal_Of__c);
            Assert.areEqual('Reversed', [SELECT Status__c FROM Transaction__c WHERE Id = :orig.transactionId].Status__c);
            try {
                TransactionService.reverse(orig.transactionId, 'again');
                Assert.fail('A reversed transaction cannot be reversed again');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('posted'));
            }
        }
        Assert.areEqual(1000, TestDataFactory.balance(accA.Id));
        Assert.areEqual(0, TestDataFactory.balance(accB.Id));
    }

    @IsTest
    static void postedFinancialRecordsAreImmutable() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact a = TestDataFactory.customer('Alpha');
        Bank_Account__c accA = TestDataFactory.account(a.Id, br.Id, 1000);
        Ledger_Entry__c entry = [SELECT Id, Transaction__c, Amount__c FROM Ledger_Entry__c WHERE Bank_Account__c = :accA.Id LIMIT 1];

        entry.Narrative__c = 'tamper';
        Database.SaveResult upd = Database.update(entry, false);
        Assert.isFalse(upd.isSuccess(), 'Ledger entries are immutable');
        Assert.isFalse(Database.delete(entry, false).isSuccess(), 'Ledger entries cannot be deleted');

        Transaction__c txn = new Transaction__c(Id = entry.Transaction__c, Amount__c = 1);
        Assert.isFalse(Database.update(txn, false).isSuccess(), 'Posted transaction amount cannot change');
        Assert.isFalse(Database.delete(txn.Id, false).isSuccess(), 'Transactions cannot be deleted');

        accA.Ledger_Balance__c = 999999;
        Assert.isFalse(Database.update(accA, false).isSuccess(), 'Balances cannot be edited directly');
    }
}
