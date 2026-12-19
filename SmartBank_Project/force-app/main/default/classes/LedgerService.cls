/**
 * Double-entry helper. A posting is a list of legs; total debits must equal total credits.
 * Each leg targets either a customer Bank_Account__c or an internal GL code (never both).
 */
public without sharing class LedgerService {

    public class Leg {
        public Id accountId;
        public String glCode;
        public String entryType;
        public Decimal amount;
        public String narrative;

        public Leg(Id accountId, String glCode, String entryType, Decimal amount, String narrative) {
            this.accountId = accountId;
            this.glCode = glCode;
            this.entryType = entryType;
            this.amount = amount == null ? null : amount.setScale(2, RoundingMode.HALF_EVEN);
            this.narrative = narrative;
        }
    }

    public static Leg debit(Id accountId, Decimal amount, String narrative) {
        return new Leg(accountId, null, BankingConstants.DEBIT, amount, narrative);
    }

    public static Leg credit(Id accountId, Decimal amount, String narrative) {
        return new Leg(accountId, null, BankingConstants.CREDIT, amount, narrative);
    }

    public static Leg debitGl(String glCode, Decimal amount, String narrative) {
        return new Leg(null, glCode, BankingConstants.DEBIT, amount, narrative);
    }

    public static Leg creditGl(String glCode, Decimal amount, String narrative) {
        return new Leg(null, glCode, BankingConstants.CREDIT, amount, narrative);
    }

    /** Throws unless every leg is well-formed and total debits == total credits. */
    public static void assertBalanced(List<Leg> legs) {
        if (legs == null || legs.size() < 2) {
            throw new BankingException('A posting needs at least two ledger legs.');
        }
        Decimal debits = 0;
        Decimal credits = 0;
        for (Leg l : legs) {
            if (l.amount == null || l.amount <= 0) {
                throw new BankingException('Every ledger leg must have a positive amount.');
            }
            if ((l.accountId == null) == String.isBlank(l.glCode)) {
                throw new BankingException('Each ledger leg must target either an account or a GL code.');
            }
            if (l.entryType == BankingConstants.DEBIT) {
                debits += l.amount;
            } else if (l.entryType == BankingConstants.CREDIT) {
                credits += l.amount;
            } else {
                throw new BankingException('Unknown ledger entry type.');
            }
        }
        if (debits != credits) {
            throw new BankingException('Posting is not balanced: debits and credits differ.');
        }
    }

    /**
     * Builds ledger entries. runningBalances (account Id -> current ledger balance) is updated in place,
     * so after the call it holds the new ledger balance of every touched account.
     */
    public static List<Ledger_Entry__c> buildEntries(Id transactionId, List<Leg> legs, Map<Id, Decimal> runningBalances, Datetime postedAt) {
        List<Ledger_Entry__c> entries = new List<Ledger_Entry__c>();
        for (Leg l : legs) {
            Ledger_Entry__c e = new Ledger_Entry__c(
                Transaction__c = transactionId,
                Bank_Account__c = l.accountId,
                GL_Code__c = l.glCode,
                Entry_Type__c = l.entryType,
                Amount__c = l.amount,
                Narrative__c = l.narrative == null ? null : l.narrative.left(255),
                Posted_Date__c = postedAt
            );
            if (l.accountId != null) {
                Decimal bal = runningBalances.get(l.accountId);
                if (bal == null) {
                    bal = 0;
                }
                bal = l.entryType == BankingConstants.CREDIT ? bal + l.amount : bal - l.amount;
                runningBalances.put(l.accountId, bal);
                e.Balance_After__c = bal;
            }
            entries.add(e);
        }
        return entries;
    }
}
