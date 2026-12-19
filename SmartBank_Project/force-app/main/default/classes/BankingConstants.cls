/**
 * Shared constants: ledger entry types, internal general-ledger (GL) codes and transaction types.
 * Sign convention for customer accounts (bank liabilities): CREDIT increases the balance, DEBIT decreases it.
 */
public class BankingConstants {
    public static final String DEBIT = 'Debit';
    public static final String CREDIT = 'Credit';

    // Internal ledger accounts used as the counter-leg for double-entry postings
    public static final String GL_CASH = 'CASH_IN_HAND';
    public static final String GL_RAIL = 'RAIL_SETTLEMENT_SIM';
    public static final String GL_FEE = 'FEE_INCOME';
    public static final String GL_LOAN = 'LOAN_PORTFOLIO';
    public static final String GL_BILLER = 'BILLER_SETTLEMENT_SIM';
    public static final String GL_DEPOSITS = 'TERM_DEPOSIT_LIABILITY';

    public static final String TXN_INTERNAL = 'Internal Transfer';
    public static final String TXN_CASH_DEPOSIT = 'Cash Deposit';
    public static final String TXN_CASH_WITHDRAWAL = 'Cash Withdrawal';
    public static final String TXN_CHEQUE = 'Cheque Clearing';
    public static final String TXN_BILL = 'Bill Payment';
    public static final String TXN_LOAN_DISBURSEMENT = 'Loan Disbursement';
    public static final String TXN_LOAN_REPAYMENT = 'Loan Repayment';
    public static final String TXN_DEPOSIT_OPENING = 'Deposit Opening';
    public static final String TXN_DEPOSIT_MATURITY = 'Deposit Maturity';
    public static final String TXN_REVERSAL = 'Reversal';

    public static final String CHANNEL_PORTAL = 'Customer Portal';
    public static final String CHANNEL_BRANCH = 'Branch';
    public static final String CHANNEL_SYSTEM = 'System';
    public static final String CHANNEL_BATCH = 'Batch';

    public static final String SIMULATION_NOTICE = 'SmartBank is a simulation. No real money has moved.';

    // Custom permission API names
    public static final String PERM_REVIEW = 'Review_Account_Applications';
    public static final String PERM_MANAGER = 'Approve_Manager_Level';
    public static final String PERM_CASH = 'Post_Cash_Operations';
    public static final String PERM_REVERSE = 'Reverse_Transactions';

    public static Boolean hasPermission(String customPermissionName) {
        return FeatureManagement.checkPermission(customPermissionName);
    }

    public static void requirePermission(String customPermissionName, String message) {
        if (!hasPermission(customPermissionName)) {
            throw new BankingException(message);
        }
    }
}
