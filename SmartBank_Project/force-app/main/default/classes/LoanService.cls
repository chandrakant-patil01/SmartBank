/**
 * Simulated loans: EMI calculation, illustrative schedule, disbursement and EMI repayment postings.
 * Outstanding amount = remaining EMIs x EMI (illustrative; includes interest).
 */
public without sharing class LoanService {

    public class Installment {
        @AuraEnabled public Integer installmentNo;
        @AuraEnabled public Date dueDate;
        @AuraEnabled public Decimal emi;
        @AuraEnabled public Decimal interestPart;
        @AuraEnabled public Decimal principalPart;
        @AuraEnabled public Decimal closingBalance;
    }

    public static Decimal calculateEmi(Decimal principal, Decimal annualRatePct, Integer months) {
        if (principal == null || principal <= 0 || months == null || months <= 0) {
            throw new BankingException('Principal and tenure must be greater than zero.');
        }
        Decimal rate = annualRatePct == null ? 0 : annualRatePct;
        if (rate == 0) {
            return principal.divide(months, 2, RoundingMode.HALF_EVEN);
        }
        Decimal r = rate.divide(1200, 10, RoundingMode.HALF_EVEN);
        Decimal factor = (1 + r).pow(months).setScale(10, RoundingMode.HALF_EVEN);
        Decimal emi = principal * r * factor / (factor - 1);
        return emi.setScale(2, RoundingMode.HALF_EVEN);
    }

    public static List<Installment> buildSchedule(Decimal principal, Decimal annualRatePct, Integer months, Date firstDueDate) {
        Decimal emi = calculateEmi(principal, annualRatePct, months);
        Decimal r = (annualRatePct == null ? 0 : annualRatePct).divide(1200, 10, RoundingMode.HALF_EVEN);
        Decimal balance = principal;
        List<Installment> rows = new List<Installment>();
        for (Integer i = 1; i <= months; i++) {
            Installment inst = new Installment();
            inst.installmentNo = i;
            inst.dueDate = firstDueDate.addMonths(i - 1);
            Decimal interest = (balance * r).setScale(2, RoundingMode.HALF_EVEN);
            Decimal principalPart = emi - interest;
            if (i == months || principalPart > balance) {
                principalPart = balance;
            }
            inst.interestPart = interest;
            inst.principalPart = principalPart;
            inst.emi = principalPart + interest;
            balance = (balance - principalPart).setScale(2, RoundingMode.HALF_EVEN);
            inst.closingBalance = balance;
            rows.add(inst);
        }
        return rows;
    }

    private static final Set<String> LOAN_TYPES = new Set<String>{ 'Personal', 'Home', 'Education', 'Vehicle' };

    /** Illustrative EMI for the product rate (no record created). */
    public static Decimal previewEmi(String loanType, Decimal principal, Integer months) {
        return calculateEmi(principal, productRate(loanType), months);
    }

    public static Decimal productRate(String loanType) {
        if (loanType == null || !LOAN_TYPES.contains(loanType)) {
            throw new BankingException('Choose a valid loan type.');
        }
        return BankingPolicyService.get('LOAN_RATE_' + loanType.toUpperCase());
    }

    /** Customer loan application (simulation). Created as Submitted; staff review/approve/disburse. */
    public static Loan__c apply(Id customerId, Id accountId, String loanType, Decimal principal, Integer months) {
        Integer owned = [SELECT COUNT() FROM Bank_Account__c WHERE Id = :accountId AND Customer__c = :customerId AND Status__c = 'Active'];
        if (owned == 0) {
            throw new BankingException('Choose one of your active accounts for repayment.');
        }
        Decimal rate = productRate(loanType);
        Decimal minAmt = BankingPolicyService.get('LOAN_MIN_AMOUNT');
        Decimal maxAmt = BankingPolicyService.get('LOAN_MAX_AMOUNT');
        if (principal == null || principal < minAmt || principal > maxAmt) {
            throw new BankingException('Loan amount must be between INR ' + minAmt + ' and INR ' + maxAmt + ' (demo limits).');
        }
        if (principal != principal.setScale(2, RoundingMode.HALF_EVEN)) {
            throw new BankingException('Amount can have at most two decimal places.');
        }
        if (months == null || months < 6 || months > 360) {
            throw new BankingException('Tenure must be between 6 and 360 months.');
        }
        Set<String> openStatuses = new Set<String>{ 'Submitted', 'Under Review', 'Approved' };
        Integer open = [SELECT COUNT() FROM Loan__c WHERE Customer__c = :customerId AND Status__c IN :openStatuses];
        if (open >= 3) {
            throw new BankingException('You already have 3 loan applications in progress.');
        }
        Loan__c loan = new Loan__c(
            Customer__c = customerId, Bank_Account__c = accountId, Loan_Type__c = loanType, Status__c = 'Submitted',
            Principal_Amount__c = principal, Annual_Interest_Rate__c = rate, Tenure_Months__c = months,
            EMI_Amount__c = calculateEmi(principal, rate, months)
        );
        insert loan;
        AuditService.log('LOAN_APPLIED', 'Loan__c', loan.Id, loanType + ' loan application ' + principal, 'Info');
        Decimal mgrLimit = BankingPolicyService.get('MANAGER_APPROVAL_LOAN_AMOUNT');
        Boolean needsManager = mgrLimit != null && principal >= mgrLimit;
        StaffAlertService.notifyStaff('New loan application' + (needsManager ? ' (manager approval)' : ''),
            loanType + ' loan of INR ' + principal + ' for ' + months + ' months is waiting for review.', loan.Id, needsManager);
        return loan;
    }

    /** Employee disburses an Approved loan into the customer's repayment account. */
    public static TransactionService.Result disburse(Id loanId) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to disburse loans.');
        Loan__c loan = lockLoan(loanId);
        if (loan.Status__c != 'Approved') {
            throw new BankingException('Only approved loans can be disbursed.');
        }
        if (loan.Bank_Account__c == null) {
            throw new BankingException('The loan has no disbursement account.');
        }
        Decimal emi = loan.EMI_Amount__c != null ? loan.EMI_Amount__c
            : calculateEmi(loan.Principal_Amount__c, loan.Annual_Interest_Rate__c, loan.Tenure_Months__c.intValue());

        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_LOAN_DISBURSEMENT;
        h.idempotencyKey = 'LOAN-DISB-' + loan.Id;
        h.toAccountId = loan.Bank_Account__c;
        h.amount = loan.Principal_Amount__c;
        h.sourceChannel = BankingConstants.CHANNEL_BRANCH;
        h.description = 'Loan disbursement (simulated) ' + loan.Name;
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debitGl(BankingConstants.GL_LOAN, loan.Principal_Amount__c, h.description),
            LedgerService.credit(loan.Bank_Account__c, loan.Principal_Amount__c, h.description)
        };
        TransactionService.Result r = TransactionService.post(h, legs);
        if (!r.duplicate) {
            loan.Status__c = 'Disbursed';
            loan.Disbursed_Date__c = Date.today();
            loan.EMI_Amount__c = emi;
            loan.Outstanding_Amount__c = (emi * loan.Tenure_Months__c).setScale(2, RoundingMode.HALF_EVEN);
            loan.Paid_Installments__c = 0;
            loan.Next_Due_Date__c = Date.today().addMonths(1);
            loan.Disbursement_Transaction__c = r.transactionId;
            update loan;
            AuditService.log('LOAN_DISBURSED', 'Loan__c', loan.Id, 'Disbursed ' + loan.Principal_Amount__c + ' (simulated)', 'Info');
        }
        return r;
    }

    /** Pays the next EMI from the repayment account. Idempotent per installment number. */
    public static TransactionService.Result repayNextEmi(Id loanId, Id customerId) {
        Loan__c loan = lockLoan(loanId);
        if (customerId != null && loan.Customer__c != customerId) {
            throw new BankingException('The selected loan is not available.');
        }
        if (loan.Status__c != 'Disbursed') {
            throw new BankingException('This loan is not open for repayment.');
        }
        Integer paid = loan.Paid_Installments__c == null ? 0 : loan.Paid_Installments__c.intValue();
        Decimal amount = loan.EMI_Amount__c;
        if (loan.Outstanding_Amount__c < amount) {
            amount = loan.Outstanding_Amount__c;
        }
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_LOAN_REPAYMENT;
        h.idempotencyKey = 'LOAN-EMI-' + loan.Id + '-' + (paid + 1);
        h.initiatingCustomerId = customerId;
        h.fromAccountId = loan.Bank_Account__c;
        h.amount = amount;
        h.sourceChannel = customerId == null ? BankingConstants.CHANNEL_BRANCH : BankingConstants.CHANNEL_PORTAL;
        h.description = 'Loan EMI ' + (paid + 1) + ' (simulated) ' + loan.Name;
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debit(loan.Bank_Account__c, amount, h.description),
            LedgerService.creditGl(BankingConstants.GL_LOAN, amount, h.description)
        };
        TransactionService.Result r = TransactionService.post(h, legs);
        if (!r.duplicate) {
            loan.Paid_Installments__c = paid + 1;
            loan.Outstanding_Amount__c = (loan.Outstanding_Amount__c - amount).setScale(2, RoundingMode.HALF_EVEN);
            loan.Is_Overdue__c = false;
            if (loan.Paid_Installments__c >= loan.Tenure_Months__c || loan.Outstanding_Amount__c <= 0) {
                loan.Outstanding_Amount__c = 0;
                loan.Status__c = 'Closed';
                loan.Next_Due_Date__c = null;
            } else {
                loan.Next_Due_Date__c = loan.Next_Due_Date__c == null ? Date.today().addMonths(1) : loan.Next_Due_Date__c.addMonths(1);
            }
            update loan;
        }
        return r;
    }

    private static Loan__c lockLoan(Id loanId) {
        List<Loan__c> rows = [
            SELECT Id, Name, Customer__c, Bank_Account__c, Status__c, Principal_Amount__c, Annual_Interest_Rate__c,
                   Tenure_Months__c, EMI_Amount__c, Outstanding_Amount__c, Paid_Installments__c, Next_Due_Date__c,
                   Disbursed_Date__c, Is_Overdue__c
            FROM Loan__c WHERE Id = :loanId FOR UPDATE
        ];
        if (rows.isEmpty()) {
            throw new BankingException('Loan not found.');
        }
        return rows[0];
    }
}
