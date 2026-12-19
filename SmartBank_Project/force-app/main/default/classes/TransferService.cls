/**
 * Internal transfers and simulated NEFT / RTGS / IMPS / UPI requests.
 * Rails never connect to a real network: money is debited from the customer and credited to an
 * internal simulation settlement GL (or to a linked SmartBank account) in one atomic posting.
 */
public without sharing class TransferService {

    public class TransferRequest {
        public Id fromAccountId;
        public String mode;               // INTERNAL, NEFT, RTGS, IMPS, UPI
        public String toAccountNumber;    // INTERNAL only
        public Id beneficiaryId;          // rails only
        public Decimal amount;
        public String remarks;
        public String idempotencyKey;     // client-generated, unique per user action
    }

    private static final Set<String> MODES = new Set<String>{ 'INTERNAL', 'NEFT', 'RTGS', 'IMPS', 'UPI' };
    private static final Set<String> OUTFLOW_TYPES = new Set<String>{ 'Internal Transfer', 'NEFT', 'RTGS', 'IMPS', 'UPI', 'Bill Payment' };

    public static TransactionService.Result submit(Id customerId, TransferRequest req, String channel) {
        validateRequest(req);
        String mode = req.mode.toUpperCase();
        Decimal amount = req.amount.setScale(2, RoundingMode.HALF_EVEN);

        Bank_Account__c fromAcc = loadOwnedAccount(req.fromAccountId, customerId);

        Decimal limitForMode = BankingPolicyService.limitForMode(mode);
        if (limitForMode != null && amount > limitForMode) {
            throw new BankingException('Amount exceeds the per-transaction limit of INR ' + limitForMode + ' for ' + mode + '.');
        }
        if (mode == 'RTGS') {
            Decimal minRtgs = BankingPolicyService.get('RTGS_MIN_AMOUNT');
            if (minRtgs != null && amount < minRtgs) {
                throw new BankingException('RTGS (simulation) requires a minimum amount of INR ' + minRtgs + '.');
            }
        }
        Decimal charge = mode == 'INTERNAL' ? 0 : BankingPolicyService.chargeForMode(mode);
        enforceDailyLimit(fromAcc.Id, amount);

        TransactionService.Header h = new TransactionService.Header();
        h.idempotencyKey = 'TR-' + fromAcc.Id + '-' + req.idempotencyKey;
        h.initiatingCustomerId = customerId;
        h.fromAccountId = fromAcc.Id;
        h.amount = amount;
        h.chargeAmount = charge;
        h.sourceChannel = String.isBlank(channel) ? BankingConstants.CHANNEL_PORTAL : channel;

        List<LedgerService.Leg> legs = new List<LedgerService.Leg>();
        String remarks = String.isBlank(req.remarks) ? '' : ' - ' + req.remarks;

        if (mode == 'INTERNAL') {
            Bank_Account__c toAcc = findInternalDestination(req.toAccountNumber, fromAcc.Id);
            h.transactionType = BankingConstants.TXN_INTERNAL;
            h.toAccountId = toAcc.Id;
            h.counterpartyDetails = 'To ' + MaskingUtil.maskAccount(toAcc.Account_Number__c);
            h.description = ('Internal transfer' + remarks).left(255);
            legs.add(LedgerService.debit(fromAcc.Id, amount, h.description));
            legs.add(LedgerService.credit(toAcc.Id, amount, 'Transfer from ' + MaskingUtil.maskAccount(fromAcc.Account_Number__c)));
        } else {
            Beneficiary__c ben = loadEligibleBeneficiary(req.beneficiaryId, customerId);
            h.transactionType = mode;
            h.toAccountId = ben.Linked_Bank_Account__c;
            h.counterpartyDetails = (ben.Name + ' ' + MaskingUtil.maskAccount(ben.Account_Number__c)).left(255);
            h.description = (mode + ' (simulated) to ' + ben.Name + remarks).left(255);
            legs.add(LedgerService.debit(fromAcc.Id, amount, h.description));
            if (ben.Linked_Bank_Account__c != null) {
                legs.add(LedgerService.credit(ben.Linked_Bank_Account__c, amount, mode + ' from ' + MaskingUtil.maskAccount(fromAcc.Account_Number__c)));
            } else {
                legs.add(LedgerService.creditGl(BankingConstants.GL_RAIL, amount, mode + ' simulated settlement'));
            }
            if (charge > 0) {
                legs.add(LedgerService.debit(fromAcc.Id, charge, mode + ' charge (simulated)'));
                legs.add(LedgerService.creditGl(BankingConstants.GL_FEE, charge, mode + ' charge'));
            }
        }
        return TransactionService.post(h, legs);
    }

    private static void validateRequest(TransferRequest req) {
        if (req == null || req.fromAccountId == null) {
            throw new BankingException('Please choose the account to transfer from.');
        }
        if (String.isBlank(req.mode) || !MODES.contains(req.mode.toUpperCase())) {
            throw new BankingException('Please choose a valid transfer mode.');
        }
        if (req.amount == null || req.amount <= 0) {
            throw new BankingException('Enter an amount greater than zero.');
        }
        if (req.amount != req.amount.setScale(2, RoundingMode.HALF_EVEN)) {
            throw new BankingException('Amount can have at most two decimal places.');
        }
        if (String.isBlank(req.idempotencyKey) || req.idempotencyKey.length() > 50) {
            throw new BankingException('A valid request reference is required.');
        }
        if (req.mode.toUpperCase() == 'INTERNAL') {
            if (String.isBlank(req.toAccountNumber)) {
                throw new BankingException('Enter the destination account number.');
            }
        } else if (req.beneficiaryId == null) {
            throw new BankingException('Please choose a beneficiary.');
        }
    }

    private static Bank_Account__c loadOwnedAccount(Id accountId, Id customerId) {
        List<Bank_Account__c> rows = [
            SELECT Id, Customer__c, Account_Number__c, Status__c FROM Bank_Account__c
            WHERE Id = :accountId AND Customer__c = :customerId LIMIT 1
        ];
        if (rows.isEmpty()) {
            throw new BankingException('The selected account is not available.');
        }
        return rows[0];
    }

    private static Bank_Account__c findInternalDestination(String accountNumber, Id fromId) {
        List<Bank_Account__c> rows = [
            SELECT Id, Account_Number__c, Status__c FROM Bank_Account__c
            WHERE Account_Number__c = :accountNumber.trim() LIMIT 1
        ];
        // Same message for unknown / inactive / same account to avoid account-number enumeration.
        if (rows.isEmpty() || rows[0].Status__c != 'Active' || rows[0].Id == fromId) {
            throw new BankingException('The destination account could not be verified.');
        }
        return rows[0];
    }

    private static Beneficiary__c loadEligibleBeneficiary(Id beneficiaryId, Id customerId) {
        List<Beneficiary__c> rows = [
            SELECT Id, Name, Account_Number__c, Status__c, Activation_Date__c, Linked_Bank_Account__c
            FROM Beneficiary__c WHERE Id = :beneficiaryId AND Customer__c = :customerId LIMIT 1
        ];
        if (rows.isEmpty()) {
            throw new BankingException('The selected beneficiary is not available.');
        }
        Beneficiary__c b = rows[0];
        if (b.Status__c != 'Active' || (b.Activation_Date__c != null && b.Activation_Date__c > System.now())) {
            throw new BankingException('This beneficiary is not yet active for transfers.');
        }
        return b;
    }

    private static void enforceDailyLimit(Id accountId, Decimal amount) {
        Decimal dailyLimit = BankingPolicyService.get('DAILY_OUTFLOW_LIMIT');
        if (dailyLimit == null) {
            return;
        }
        Set<String> types = OUTFLOW_TYPES;
        List<AggregateResult> agg = [
            SELECT SUM(Amount__c) total FROM Transaction__c
            WHERE From_Account__c = :accountId AND Status__c = 'Posted'
              AND Transaction_Type__c IN :types AND Posted_Date__c = TODAY
        ];
        Decimal used = agg.isEmpty() || agg[0].get('total') == null ? 0 : (Decimal) agg[0].get('total');
        if (used + amount > dailyLimit) {
            throw new BankingException('This transfer would exceed your daily limit of INR ' + dailyLimit + ' (demo limit).');
        }
    }
}
