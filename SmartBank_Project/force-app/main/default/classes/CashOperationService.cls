/**
 * Branch cash deposit / withdrawal (employee only, simulated). Counter-leg is the CASH_IN_HAND GL.
 */
public without sharing class CashOperationService {

    public static TransactionService.Result deposit(Id accountId, Decimal amount, String reference, String requestKey) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to post cash operations.');
        validate(accountId, amount, requestKey);
        Decimal limitAmt = BankingPolicyService.get('CASH_DEPOSIT_LIMIT');
        if (limitAmt != null && amount > limitAmt) {
            throw new BankingException('Cash deposit exceeds the demo limit of INR ' + limitAmt + '.');
        }
        TransactionService.Header h = header(BankingConstants.TXN_CASH_DEPOSIT, 'CASH-D-', accountId, amount, reference, requestKey);
        h.toAccountId = accountId;
        h.fromAccountId = null;
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debitGl(BankingConstants.GL_CASH, amount, h.description),
            LedgerService.credit(accountId, amount, h.description)
        };
        return TransactionService.post(h, legs);
    }

    public static TransactionService.Result withdraw(Id accountId, Decimal amount, String reference, String requestKey) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to post cash operations.');
        validate(accountId, amount, requestKey);
        Decimal limitAmt = BankingPolicyService.get('CASH_WITHDRAWAL_LIMIT');
        if (limitAmt != null && amount > limitAmt) {
            throw new BankingException('Cash withdrawal exceeds the demo limit of INR ' + limitAmt + '.');
        }
        TransactionService.Header h = header(BankingConstants.TXN_CASH_WITHDRAWAL, 'CASH-W-', accountId, amount, reference, requestKey);
        h.fromAccountId = accountId;
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debit(accountId, amount, h.description),
            LedgerService.creditGl(BankingConstants.GL_CASH, amount, h.description)
        };
        return TransactionService.post(h, legs);
    }

    private static void validate(Id accountId, Decimal amount, String requestKey) {
        if (accountId == null) {
            throw new BankingException('Choose an account.');
        }
        if (amount == null || amount <= 0) {
            throw new BankingException('Enter an amount greater than zero.');
        }
        if (String.isBlank(requestKey)) {
            throw new BankingException('A request reference is required.');
        }
    }

    private static TransactionService.Header header(String type, String prefix, Id accountId, Decimal amount, String reference, String requestKey) {
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = type;
        h.idempotencyKey = prefix + accountId + '-' + requestKey;
        h.amount = amount;
        h.sourceChannel = BankingConstants.CHANNEL_BRANCH;
        h.description = (type + ' (simulated, branch)' + (String.isBlank(reference) ? '' : ' ref ' + reference)).left(255);
        return h;
    }
}
