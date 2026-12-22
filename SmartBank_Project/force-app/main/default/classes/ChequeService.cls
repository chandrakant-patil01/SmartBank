/**
 * Cheque lifecycle helper. Status transitions are validated by ChequeTriggerHandler; this service adds the
 * money movement on clearing. Clearing is idempotent (key per cheque) and a Stopped cheque can never clear.
 */
public without sharing class ChequeService {

    /** Customer requests a cheque book for one of their active accounts. */
    public static Cheque_Book__c requestBook(Id customerId, Id accountId, Integer leaves) {
        Integer owned = [SELECT COUNT() FROM Bank_Account__c WHERE Id = :accountId AND Customer__c = :customerId AND Status__c = 'Active'];
        if (owned == 0) {
            throw new BankingException('The selected account is not available.');
        }
        if (leaves == null || (leaves != 10 && leaves != 25 && leaves != 50 && leaves != 100)) {
            throw new BankingException('Choose 10, 25, 50 or 100 leaves.');
        }
        Set<String> pending = new Set<String>{ 'Requested' };
        Integer open = [SELECT COUNT() FROM Cheque_Book__c WHERE Bank_Account__c = :accountId AND Status__c IN :pending];
        if (open > 0) {
            throw new BankingException('A cheque book request is already pending for this account.');
        }
        Cheque_Book__c book = new Cheque_Book__c(Customer__c = customerId, Bank_Account__c = accountId, Status__c = 'Requested', Leaves__c = leaves);
        insert book;
        StaffAlertService.notifyStaff('Cheque book requested', leaves + '-leaf cheque book is waiting to be issued.', book.Id, false);
        return book;
    }

    /** Employee issues a requested cheque book and generates its cheque leaves. */
    public static Integer issueChequeBook(Id bookId) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to process cheques.');
        List<Cheque_Book__c> rows = [SELECT Id, Customer__c, Bank_Account__c, Status__c, Leaves__c FROM Cheque_Book__c WHERE Id = :bookId FOR UPDATE];
        if (rows.isEmpty()) {
            throw new BankingException('Cheque book not found.');
        }
        Cheque_Book__c book = rows[0];
        if (book.Status__c != 'Requested') {
            throw new BankingException('Only a requested cheque book can be issued.');
        }
        Integer leaves = book.Leaves__c == null ? 25 : book.Leaves__c.intValue();
        Integer existing = [SELECT COUNT() FROM Cheque__c WHERE Bank_Account__c = :book.Bank_Account__c];
        Integer start = 100001 + existing;
        List<Cheque__c> cheques = new List<Cheque__c>();
        for (Integer i = 0; i < leaves; i++) {
            cheques.add(new Cheque__c(
                Cheque_Book__c = book.Id, Bank_Account__c = book.Bank_Account__c, Customer__c = book.Customer__c,
                Cheque_Number__c = String.valueOf(start + i), Status__c = 'Issued'));
        }
        insert cheques;
        book.Status__c = 'Issued';
        book.Start_Number__c = start;
        book.End_Number__c = start + leaves - 1;
        update book;
        AuditService.log('CHEQUE_BOOK_ISSUED', 'Cheque_Book__c', book.Id, leaves + ' leaves from ' + start, 'Info');
        return leaves;
    }

    /** Customer stop-payment on an Issued or Deposited cheque they own. */
    public static void customerStop(Id customerId, Id chequeId, String reason) {
        if (String.isBlank(reason)) {
            throw new BankingException('A reason is required to stop a cheque.');
        }
        List<Cheque__c> rows = [
            SELECT Id, Status__c FROM Cheque__c
            WHERE Id = :chequeId AND Bank_Account__r.Customer__c = :customerId FOR UPDATE
        ];
        if (rows.isEmpty()) {
            throw new BankingException('The selected cheque is not available.');
        }
        if (rows[0].Status__c != 'Issued' && rows[0].Status__c != 'Deposited') {
            throw new BankingException('Payment can only be stopped on an issued or deposited cheque.');
        }
        rows[0].Status__c = 'Stopped';
        rows[0].Stop_Reason__c = reason.left(255);
        update rows[0];
        AuditService.log('CHEQUE_STOPPED', 'Cheque__c', chequeId, 'Customer stop payment: ' + reason, 'Warning');
    }

    public static void deposit(Id chequeId, Id depositAccountId) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to process cheques.');
        Cheque__c c = lockCheque(chequeId);
        c.Deposit_Account__c = depositAccountId;
        c.Status__c = 'Deposited';
        update c;
    }

    public static void sendForClearing(Id chequeId) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to process cheques.');
        Cheque__c c = lockCheque(chequeId);
        c.Status__c = 'Under Clearing';
        update c;
    }

    public static void stopPayment(Id chequeId, String reason) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to process cheques.');
        if (String.isBlank(reason)) {
            throw new BankingException('A reason is required to stop a cheque.');
        }
        Cheque__c c = lockCheque(chequeId);
        c.Status__c = 'Stopped';
        c.Stop_Reason__c = reason.left(255);
        update c;
        AuditService.log('CHEQUE_STOPPED', 'Cheque__c', chequeId, reason, 'Warning');
    }

    public static void bounce(Id chequeId, String reason) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to process cheques.');
        Cheque__c c = lockCheque(chequeId);
        c.Status__c = 'Bounced';
        c.Stop_Reason__c = reason == null ? null : reason.left(255);
        update c;
    }

    /** Clears a cheque that is Under Clearing: debits the drawer, credits the deposit account. */
    public static TransactionService.Result clear(Id chequeId) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to process cheques.');
        Cheque__c c = lockCheque(chequeId);
        if (c.Status__c != 'Under Clearing') {
            throw new BankingException('Only a cheque that is under clearing can be cleared (current status: ' + c.Status__c + ').');
        }
        if (c.Bank_Account__c == null || c.Deposit_Account__c == null || c.Amount__c == null || c.Amount__c <= 0) {
            throw new BankingException('The cheque needs a drawer account, a deposit account and an amount.');
        }
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_CHEQUE;
        h.idempotencyKey = 'CHQ-CLR-' + c.Id;
        h.fromAccountId = c.Bank_Account__c;
        h.toAccountId = c.Deposit_Account__c;
        h.amount = c.Amount__c;
        h.sourceChannel = BankingConstants.CHANNEL_BRANCH;
        h.description = 'Cheque clearing (simulated) ' + c.Cheque_Number__c;
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debit(c.Bank_Account__c, c.Amount__c, h.description),
            LedgerService.credit(c.Deposit_Account__c, c.Amount__c, h.description)
        };
        TransactionService.Result r = TransactionService.post(h, legs);
        c.Status__c = 'Cleared';
        c.Cleared_Date__c = Date.today();
        c.Clearing_Transaction__c = r.transactionId;
        update c;
        return r;
    }

    private static Cheque__c lockCheque(Id chequeId) {
        List<Cheque__c> rows = [
            SELECT Id, Status__c, Bank_Account__c, Deposit_Account__c, Amount__c, Cheque_Number__c
            FROM Cheque__c WHERE Id = :chequeId FOR UPDATE
        ];
        if (rows.isEmpty()) {
            throw new BankingException('Cheque not found.');
        }
        return rows[0];
    }
}
