/**
 * Configurable demo limits, charges and rates. Values come from Banking_Policy__mdt records
 * (DeveloperName = key). Hard-coded defaults are only a safety net if a record is missing.
 * These are demonstration values, not representations of real bank terms.
 */
public without sharing class BankingPolicyService {

    @TestVisible private static Map<String, Decimal> overrides = new Map<String, Decimal>();

    private static final Map<String, Decimal> DEFAULTS = new Map<String, Decimal>{
        'INTERNAL_TXN_LIMIT' => 100000,
        'NEFT_TXN_LIMIT' => 500000,
        'RTGS_MIN_AMOUNT' => 200000,
        'RTGS_TXN_LIMIT' => 1000000,
        'IMPS_TXN_LIMIT' => 500000,
        'UPI_TXN_LIMIT' => 100000,
        'DAILY_OUTFLOW_LIMIT' => 1000000,
        'NEFT_CHARGE' => 2.5,
        'RTGS_CHARGE' => 25,
        'IMPS_CHARGE' => 5,
        'UPI_CHARGE' => 0,
        'CASH_DEPOSIT_LIMIT' => 200000,
        'CASH_WITHDRAWAL_LIMIT' => 50000,
        'DORMANCY_DAYS' => 365,
        'BENEFICIARY_COOLING_HOURS' => 0,
        'LOAN_REMINDER_DAYS' => 5,
        'FD_MIN_AMOUNT' => 1000,
        'FD_ANNUAL_RATE' => 6.5,
        'RD_ANNUAL_RATE' => 6.0,
        'MANAGER_APPROVAL_LOAN_AMOUNT' => 500000,
        'LOAN_RATE_PERSONAL' => 12,
        'LOAN_RATE_HOME' => 8.5,
        'LOAN_RATE_EDUCATION' => 9,
        'LOAN_RATE_VEHICLE' => 10,
        'LOAN_MIN_AMOUNT' => 10000,
        'LOAN_MAX_AMOUNT' => 5000000
    };

    public static Decimal get(String key) {
        if (overrides.containsKey(key)) {
            return overrides.get(key);
        }
        Banking_Policy__mdt rec = Banking_Policy__mdt.getInstance(key);
        if (rec != null && rec.Value__c != null) {
            return rec.Value__c;
        }
        return DEFAULTS.get(key);
    }

    public static Integer getInteger(String key) {
        Decimal v = get(key);
        return v == null ? 0 : v.intValue();
    }

    /** Per-transaction limit for a transfer mode (INTERNAL, NEFT, RTGS, IMPS, UPI). */
    public static Decimal limitForMode(String mode) {
        return get(mode + '_TXN_LIMIT') != null ? get(mode + '_TXN_LIMIT') : get('INTERNAL_TXN_LIMIT');
    }

    public static Decimal chargeForMode(String mode) {
        Decimal c = get(mode + '_CHARGE');
        return c == null ? 0 : c;
    }
}
