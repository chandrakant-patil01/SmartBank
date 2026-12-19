/**
 * Explicit, narrowly-scoped switches that let trusted services write system-maintained fields.
 * Triggers reject changes to balances / posted transaction status unless the switch is open.
 * Always open a switch inside try/finally and close it immediately after the DML.
 */
public class FinancialContext {
    public static Boolean balanceWriteAllowed = false;
    public static Boolean transactionStatusChangeAllowed = false;
}
