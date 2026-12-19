/**
 * Central, synchronous, atomic financial posting service (the ONLY place that creates
 * Transaction__c / Ledger_Entry__c rows and moves account balances).
 *
 * Runs in system mode on purpose: a transfer must debit one customer's account and credit
 * another's. Authorization is therefore explicit: callers pass the initiating customer and this
 * class verifies that customer owns the debited account. Sharing is not relied upon here.
 *
 * Sequence: idempotency check -> lock accounts (deterministic order) -> validate -> savepoint ->
 * insert transaction + balanced ledger entries -> update balances -> notifications/audit.
 * Any failure rolls back to the savepoint, so no partial debit or credit is retained.
 * Only after a successful posting is post-commit work (notification delivery) enqueued.
 */
public without sharing class TransactionService {

    public class Header {
        public String transactionType;
        public String idempotencyKey;
        public Id initiatingCustomerId;   // when set, the debited account must belong to this Contact
        public Id fromAccountId;          // informational / ownership check
        public Id toAccountId;            // informational
        public Decimal amount;            // principal amount of the operation
        public Decimal chargeAmount = 0;
        public String description;
        public String counterpartyDetails; // masked text only
        public String sourceChannel = BankingConstants.CHANNEL_PORTAL;
        public Id reversalOfId;
        public Boolean notifyCustomers = true;
    }

    public class Result {
        public Id transactionId;
        public String reference;
        public String status;
        public Boolean duplicate = false;
        public Decimal amount;
        public Decimal chargeAmount;
        public Datetime postedAt;
        public String transactionType;
        public String message;
    }

    public static Result post(Header h, List<LedgerService.Leg> legs) {
        validateHeader(h);
        LedgerService.assertBalanced(legs);

        Transaction__c existing = findByKey(h.idempotencyKey);
        if (existing != null) {
            return duplicateResult(existing, h);
        }

        Map<Id, Bank_Account__c> accounts = lockAccounts(accountIds(legs));

        // Re-check after acquiring locks: a concurrent identical request may have just committed.
        existing = findByKey(h.idempotencyKey);
        if (existing != null) {
            return duplicateResult(existing, h);
        }

        validateAccounts(h, legs, accounts);

        Savepoint sp = Database.setSavepoint();
        try {
            Datetime postedAt = System.now();
            Id ownerCustomer = resolveCustomer(h, legs, accounts);
            Transaction__c txn = new Transaction__c(
                Transaction_Reference__c = generateReference(),
                Idempotency_Key__c = h.idempotencyKey,
                Transaction_Type__c = h.transactionType,
                Status__c = 'Posted',
                Amount__c = h.amount.setScale(2, RoundingMode.HALF_EVEN),
                Charge_Amount__c = h.chargeAmount == null ? 0 : h.chargeAmount,
                From_Account__c = h.fromAccountId,
                To_Account__c = h.toAccountId,
                Customer__c = ownerCustomer,
                Counterparty_Details__c = h.counterpartyDetails == null ? null : h.counterpartyDetails.left(255),
                Description__c = h.description == null ? null : h.description.left(255),
                Posted_Date__c = postedAt,
                Reversal_Of__c = h.reversalOfId,
                Is_Simulation__c = true,
                Source_Channel__c = h.sourceChannel
            );
            insert txn;

            Map<Id, Decimal> running = new Map<Id, Decimal>();
            for (Bank_Account__c a : accounts.values()) {
                running.put(a.Id, a.Ledger_Balance__c == null ? 0 : a.Ledger_Balance__c);
            }
            List<Ledger_Entry__c> entries = LedgerService.buildEntries(txn.Id, legs, running, postedAt);
            insert entries;

            Map<Id, Decimal> touched = new Map<Id, Decimal>();
            for (Id accId : accountIds(legs)) {
                touched.put(accId, running.get(accId));
            }
            BalanceService.applyBalances(accounts, touched, postedAt);

            if (h.reversalOfId != null) {
                FinancialContext.transactionStatusChangeAllowed = true;
                try {
                    update new Transaction__c(Id = h.reversalOfId, Status__c = 'Reversed');
                } finally {
                    FinancialContext.transactionStatusChangeAllowed = false;
                }
            }

            List<Audit_Log__c> audits = new List<Audit_Log__c>{
                AuditService.build('TRANSACTION_POSTED', 'Transaction__c', txn.Id,
                    h.transactionType + ' ' + h.amount + ' via ' + h.sourceChannel + (h.reversalOfId != null ? ' (reversal)' : ''), 'Info')
            };
            AuditService.insertAll(audits);

            if (h.notifyCustomers) {
                queueNotifications(txn, legs, accounts);
            }

            Transaction__c saved = [SELECT Id, Name, Transaction_Reference__c, Status__c, Posted_Date__c FROM Transaction__c WHERE Id = :txn.Id];
            Result r = new Result();
            r.transactionId = saved.Id;
            r.reference = saved.Transaction_Reference__c;
            r.status = saved.Status__c;
            r.amount = txn.Amount__c;
            r.chargeAmount = txn.Charge_Amount__c;
            r.postedAt = saved.Posted_Date__c;
            r.transactionType = h.transactionType;
            r.message = BankingConstants.SIMULATION_NOTICE;
            return r;
        } catch (DmlException e) {
            Database.rollback(sp);
            if (isDuplicateValue(e)) {
                Transaction__c winner = findByKey(h.idempotencyKey);
                if (winner != null) {
                    return duplicateResult(winner, h);
                }
            }
            logFailure(e);
            throw new BankingException(firstDmlMessage(e));
        } catch (BankingException e) {
            Database.rollback(sp);
            throw e;
        } catch (Exception e) {
            Database.rollback(sp);
            logFailure(e);
            throw new BankingException('We could not complete this transaction. No money was moved. Ref: ' + AuditService.newCorrelationId());
        }
    }

    /**
     * Reverses a posted transaction by posting the mirror-image entries and linking them to the original.
     * Original entries are never edited or deleted.
     */
    public static Result reverse(Id originalTransactionId, String reason) {
        BankingConstants.requirePermission(BankingConstants.PERM_REVERSE, 'You do not have permission to reverse transactions.');
        if (String.isBlank(reason)) {
            throw new BankingException('A reason is required to reverse a transaction.');
        }
        List<Transaction__c> origs = [
            SELECT Id, Transaction_Reference__c, Status__c, Amount__c, From_Account__c, To_Account__c, Customer__c
            FROM Transaction__c WHERE Id = :originalTransactionId FOR UPDATE
        ];
        if (origs.isEmpty()) {
            throw new BankingException('Transaction not found.');
        }
        Transaction__c orig = origs[0];
        if (orig.Status__c != 'Posted') {
            throw new BankingException('Only posted transactions can be reversed.');
        }
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>();
        for (Ledger_Entry__c le : [
            SELECT Bank_Account__c, GL_Code__c, Entry_Type__c, Amount__c
            FROM Ledger_Entry__c WHERE Transaction__c = :orig.Id ORDER BY Name
        ]) {
            String flipped = le.Entry_Type__c == BankingConstants.DEBIT ? BankingConstants.CREDIT : BankingConstants.DEBIT;
            legs.add(new LedgerService.Leg(le.Bank_Account__c, le.GL_Code__c, flipped, le.Amount__c,
                'Reversal of ' + orig.Transaction_Reference__c));
        }
        Header h = new Header();
        h.transactionType = BankingConstants.TXN_REVERSAL;
        h.idempotencyKey = 'REV-' + orig.Id;
        h.amount = orig.Amount__c;
        h.fromAccountId = orig.To_Account__c;
        h.toAccountId = orig.From_Account__c;
        h.description = ('Reversal of ' + orig.Transaction_Reference__c + ': ' + reason).left(255);
        h.sourceChannel = BankingConstants.CHANNEL_BRANCH;
        h.reversalOfId = orig.Id;
        Result r = post(h, legs);
        if (!r.duplicate) {
            AuditService.log('TRANSACTION_REVERSED', 'Transaction__c', orig.Id, reason, 'Warning');
        }
        return r;
    }

    // ------------------------------------------------------------------ helpers

    private static void validateHeader(Header h) {
        if (h == null || String.isBlank(h.idempotencyKey)) {
            throw new BankingException('A unique request reference is required.');
        }
        if (h.idempotencyKey.length() > 80) {
            throw new BankingException('The request reference is too long.');
        }
        if (String.isBlank(h.transactionType)) {
            throw new BankingException('Transaction type is required.');
        }
        if (h.amount == null || h.amount <= 0) {
            throw new BankingException('Amount must be greater than zero.');
        }
        if (h.amount != h.amount.setScale(2, RoundingMode.HALF_EVEN)) {
            throw new BankingException('Amount can have at most two decimal places.');
        }
    }

    private static List<Id> accountIds(List<LedgerService.Leg> legs) {
        Set<Id> ids = new Set<Id>();
        for (LedgerService.Leg l : legs) {
            if (l.accountId != null) {
                ids.add(l.accountId);
            }
        }
        return new List<Id>(ids);
    }

    /**
     * Locks accounts one by one in ascending Id order so concurrent multi-account postings
     * always acquire locks in the same order (avoids deadlocks). SOQL FOR UPDATE cannot be combined
     * with ORDER BY, and at most a handful of accounts are involved in any posting.
     */
    private static Map<Id, Bank_Account__c> lockAccounts(List<Id> ids) {
        List<String> sorted = new List<String>();
        for (Id i : ids) {
            sorted.add(String.valueOf(i));
        }
        sorted.sort();
        Map<Id, Bank_Account__c> result = new Map<Id, Bank_Account__c>();
        for (String idStr : sorted) {
            Id accId = (Id) idStr;
            List<Bank_Account__c> rows = [
                SELECT Id, Name, Account_Number__c, Customer__c, Status__c, Ledger_Balance__c, Available_Balance__c
                FROM Bank_Account__c WHERE Id = :accId FOR UPDATE
            ];
            if (rows.isEmpty()) {
                throw new BankingException('An account involved in this transaction could not be found.');
            }
            result.put(accId, rows[0]);
        }
        return result;
    }

    private static void validateAccounts(Header h, List<LedgerService.Leg> legs, Map<Id, Bank_Account__c> accounts) {
        Map<Id, Decimal> net = new Map<Id, Decimal>();
        for (LedgerService.Leg l : legs) {
            if (l.accountId == null) {
                continue;
            }
            Bank_Account__c a = accounts.get(l.accountId);
            if (a.Status__c != 'Active') {
                throw new BankingException('Account ' + MaskingUtil.maskAccount(a.Account_Number__c) + ' is not active (' + a.Status__c + ').');
            }
            Decimal cur = net.get(l.accountId) == null ? 0 : net.get(l.accountId);
            net.put(l.accountId, l.entryType == BankingConstants.CREDIT ? cur + l.amount : cur - l.amount);
        }
        if (h.initiatingCustomerId != null && h.fromAccountId != null) {
            Bank_Account__c src = accounts.get(h.fromAccountId);
            if (src == null || src.Customer__c != h.initiatingCustomerId) {
                throw new BankingException('You are not authorised to use the selected account.');
            }
        }
        for (Id accId : net.keySet()) {
            Decimal delta = net.get(accId);
            if (delta < 0) {
                Bank_Account__c a = accounts.get(accId);
                Decimal avail = a.Available_Balance__c == null ? 0 : a.Available_Balance__c;
                if (avail + delta < 0) {
                    throw new BankingException('Insufficient funds in account ' + MaskingUtil.maskAccount(a.Account_Number__c) + '.');
                }
            }
        }
    }

    private static Id resolveCustomer(Header h, List<LedgerService.Leg> legs, Map<Id, Bank_Account__c> accounts) {
        if (h.initiatingCustomerId != null) {
            return h.initiatingCustomerId;
        }
        for (LedgerService.Leg l : legs) {
            if (l.accountId != null && accounts.get(l.accountId).Customer__c != null) {
                return accounts.get(l.accountId).Customer__c;
            }
        }
        return null;
    }

    private static Transaction__c findByKey(String key) {
        List<Transaction__c> rows = [
            SELECT Id, Transaction_Reference__c, Status__c, Amount__c, Charge_Amount__c, From_Account__c, Posted_Date__c, Transaction_Type__c
            FROM Transaction__c WHERE Idempotency_Key__c = :key LIMIT 1
        ];
        return rows.isEmpty() ? null : rows[0];
    }

    private static Result duplicateResult(Transaction__c existing, Header h) {
        if (existing.Amount__c != h.amount.setScale(2, RoundingMode.HALF_EVEN) || existing.From_Account__c != h.fromAccountId) {
            throw new BankingException('This request reference was already used for a different transaction.');
        }
        Result r = new Result();
        r.transactionId = existing.Id;
        r.reference = existing.Transaction_Reference__c;
        r.status = existing.Status__c;
        r.duplicate = true;
        r.amount = existing.Amount__c;
        r.chargeAmount = existing.Charge_Amount__c;
        r.postedAt = existing.Posted_Date__c;
        r.transactionType = existing.Transaction_Type__c;
        r.message = 'Duplicate request ignored. Showing the original result.';
        return r;
    }

    private static void queueNotifications(Transaction__c txn, List<LedgerService.Leg> legs, Map<Id, Bank_Account__c> accounts) {
        Map<Id, Decimal> debitByAcc = new Map<Id, Decimal>();
        Map<Id, Decimal> creditByAcc = new Map<Id, Decimal>();
        for (LedgerService.Leg l : legs) {
            if (l.accountId == null) {
                continue;
            }
            Map<Id, Decimal> target = l.entryType == BankingConstants.DEBIT ? debitByAcc : creditByAcc;
            target.put(l.accountId, (target.get(l.accountId) == null ? 0 : target.get(l.accountId)) + l.amount);
        }
        List<Notification__c> notes = new List<Notification__c>();
        for (Id accId : debitByAcc.keySet()) {
            Bank_Account__c a = accounts.get(accId);
            notes.add(NotificationService.build(a.Customer__c, 'Debit alert',
                'INR ' + debitByAcc.get(accId) + ' debited from ' + MaskingUtil.maskAccount(a.Account_Number__c) + '. Ref ' + txn.Transaction_Reference__c + '. (Simulation)',
                'In-App', txn.Id, 'TXN:' + txn.Id + ':D:' + accId));
        }
        for (Id accId : creditByAcc.keySet()) {
            Bank_Account__c a = accounts.get(accId);
            notes.add(NotificationService.build(a.Customer__c, 'Credit alert',
                'INR ' + creditByAcc.get(accId) + ' credited to ' + MaskingUtil.maskAccount(a.Account_Number__c) + '. Ref ' + txn.Transaction_Reference__c + '. (Simulation)',
                'In-App', txn.Id, 'TXN:' + txn.Id + ':C:' + accId));
        }
        NotificationService.queue(notes);
    }

    private static String generateReference() {
        String stamp = System.now().formatGmt('yyMMddHHmmss');
        Long rnd = Math.mod(Math.abs(Crypto.getRandomLong()), 900000L) + 100000L;
        return 'SB' + stamp + String.valueOf(rnd);
    }

    private static Boolean isDuplicateValue(DmlException e) {
        for (Integer i = 0; i < e.getNumDml(); i++) {
            if (e.getDmlType(i) == StatusCode.DUPLICATE_VALUE) {
                return true;
            }
        }
        return false;
    }

    private static String firstDmlMessage(DmlException e) {
        return e.getNumDml() > 0 ? e.getDmlMessage(0) : e.getMessage();
    }

    private static void logFailure(Exception e) {
        System.debug(LoggingLevel.ERROR, 'TransactionService failure: ' + e.getTypeName() + ' ' + e.getMessage());
    }
}
