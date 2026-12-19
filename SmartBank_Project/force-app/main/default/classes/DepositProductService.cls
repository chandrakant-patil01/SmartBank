/**
 * Simulated FD / RD products. Maturity values are ILLUSTRATIVE:
 *  - FD: quarterly compounding, tenure must be a multiple of 3 months
 *  - RD: monthly compounding annuity-due approximation
 */
public without sharing class DepositProductService {

    public static Decimal fdMaturityAmount(Decimal principal, Decimal annualRatePct, Integer months) {
        if (principal == null || principal <= 0 || months == null || months <= 0) {
            throw new BankingException('Principal and tenure must be greater than zero.');
        }
        if (Math.mod(months, 3) != 0) {
            throw new BankingException('FD tenure must be a multiple of 3 months (demo assumption).');
        }
        Decimal q = (annualRatePct == null ? 0 : annualRatePct).divide(400, 10, RoundingMode.HALF_EVEN);
        Integer quarters = Decimal.valueOf(months).divide(3, 0, RoundingMode.DOWN).intValue();
        return (principal * (1 + q).pow(quarters)).setScale(2, RoundingMode.HALF_EVEN);
    }

    public static Decimal rdMaturityAmount(Decimal monthly, Decimal annualRatePct, Integer months) {
        if (monthly == null || monthly <= 0 || months == null || months <= 0) {
            throw new BankingException('Installment and tenure must be greater than zero.');
        }
        Decimal j = (annualRatePct == null ? 0 : annualRatePct).divide(1200, 10, RoundingMode.HALF_EVEN);
        if (j == 0) {
            return (monthly * months).setScale(2, RoundingMode.HALF_EVEN);
        }
        Decimal growth = (1 + j).pow(months).setScale(10, RoundingMode.HALF_EVEN);
        return (monthly * ((growth - 1).divide(j, 10, RoundingMode.HALF_EVEN)) * (1 + j)).setScale(2, RoundingMode.HALF_EVEN);
    }

    public static Fixed_Deposit__c openFixedDeposit(Id customerId, Id accountId, Decimal principal, Integer months, String requestKey) {
        Decimal minAmt = BankingPolicyService.get('FD_MIN_AMOUNT');
        if (minAmt != null && principal != null && principal < minAmt) {
            throw new BankingException('Minimum FD amount is INR ' + minAmt + ' (demo).');
        }
        Decimal rate = BankingPolicyService.get('FD_ANNUAL_RATE');
        Decimal maturity = fdMaturityAmount(principal, rate, months);

        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_DEPOSIT_OPENING;
        h.idempotencyKey = 'FD-OPEN-' + accountId + '-' + requestKey;
        h.initiatingCustomerId = customerId;
        h.fromAccountId = accountId;
        h.amount = principal;
        h.description = 'Fixed deposit opening (simulated)';
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debit(accountId, principal, h.description),
            LedgerService.creditGl(BankingConstants.GL_DEPOSITS, principal, h.description)
        };
        TransactionService.Result r = TransactionService.post(h, legs);
        if (r.duplicate) {
            List<Fixed_Deposit__c> existing = [SELECT Id, Name, Status__c, Maturity_Amount__c, Maturity_Date__c FROM Fixed_Deposit__c WHERE Opening_Transaction__c = :r.transactionId LIMIT 1];
            if (!existing.isEmpty()) {
                return existing[0];
            }
        }
        Fixed_Deposit__c fd = new Fixed_Deposit__c(
            Customer__c = customerId,
            Source_Account__c = accountId,
            Principal_Amount__c = principal,
            Annual_Interest_Rate__c = rate,
            Tenure_Months__c = months,
            Start_Date__c = Date.today(),
            Maturity_Date__c = Date.today().addMonths(months),
            Maturity_Amount__c = maturity,
            Status__c = 'Active',
            Opening_Transaction__c = r.transactionId
        );
        insert fd;
        AuditService.log('FD_OPENED', 'Fixed_Deposit__c', fd.Id, 'Simulated FD ' + principal + ' for ' + months + ' months', 'Info');
        return fd;
    }

    public static Recurring_Deposit__c openRecurringDeposit(Id customerId, Id accountId, Decimal monthly, Integer months) {
        Integer owned = [SELECT COUNT() FROM Bank_Account__c WHERE Id = :accountId AND Customer__c = :customerId AND Status__c = 'Active'];
        if (owned == 0) {
            throw new BankingException('The selected account is not available.');
        }
        Decimal rate = BankingPolicyService.get('RD_ANNUAL_RATE');
        Recurring_Deposit__c rd = new Recurring_Deposit__c(
            Customer__c = customerId,
            Source_Account__c = accountId,
            Monthly_Installment__c = monthly,
            Annual_Interest_Rate__c = rate,
            Tenure_Months__c = months,
            Installments_Paid__c = 0,
            Start_Date__c = Date.today(),
            Maturity_Date__c = Date.today().addMonths(months),
            Maturity_Amount__c = rdMaturityAmount(monthly, rate, months),
            Status__c = 'Active'
        );
        insert rd;
        return rd;
    }

    /** Debits one RD installment. Idempotent per installment number. */
    public static TransactionService.Result payRdInstallment(Id rdId, Id customerId) {
        List<Recurring_Deposit__c> rows = [
            SELECT Id, Customer__c, Source_Account__c, Monthly_Installment__c, Installments_Paid__c, Tenure_Months__c, Status__c
            FROM Recurring_Deposit__c WHERE Id = :rdId FOR UPDATE
        ];
        if (rows.isEmpty() || (customerId != null && rows[0].Customer__c != customerId)) {
            throw new BankingException('The selected deposit is not available.');
        }
        Recurring_Deposit__c rd = rows[0];
        Integer paid = rd.Installments_Paid__c == null ? 0 : rd.Installments_Paid__c.intValue();
        if (rd.Status__c != 'Active' || paid >= rd.Tenure_Months__c) {
            throw new BankingException('No further installments are due on this deposit.');
        }
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_DEPOSIT_OPENING;
        h.idempotencyKey = 'RD-INST-' + rd.Id + '-' + (paid + 1);
        h.initiatingCustomerId = customerId;
        h.fromAccountId = rd.Source_Account__c;
        h.amount = rd.Monthly_Installment__c;
        h.description = 'RD installment ' + (paid + 1) + ' (simulated)';
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debit(rd.Source_Account__c, rd.Monthly_Installment__c, h.description),
            LedgerService.creditGl(BankingConstants.GL_DEPOSITS, rd.Monthly_Installment__c, h.description)
        };
        TransactionService.Result r = TransactionService.post(h, legs);
        if (!r.duplicate) {
            rd.Installments_Paid__c = paid + 1;
            update rd;
        }
        return r;
    }

    /**
     * Employee processes a matured FD/RD: credits the maturity amount to the source account.
     * Terminal status 'Matured' (enforced by trigger) prevents duplicate maturity processing.
     */
    public static TransactionService.Result processMaturity(Id depositId) {
        BankingConstants.requirePermission(BankingConstants.PERM_CASH, 'You do not have permission to process deposit maturities.');
        String objName = depositId.getSobjectType().getDescribe().getName();
        Id sourceAccountId;
        Decimal maturityAmount;
        Date maturityDate;
        String status;
        SObject deposit;
        if (objName == 'Fixed_Deposit__c') {
            Fixed_Deposit__c fd = [SELECT Id, Source_Account__c, Maturity_Amount__c, Maturity_Date__c, Status__c FROM Fixed_Deposit__c WHERE Id = :depositId FOR UPDATE];
            sourceAccountId = fd.Source_Account__c; maturityAmount = fd.Maturity_Amount__c; maturityDate = fd.Maturity_Date__c; status = fd.Status__c; deposit = fd;
        } else if (objName == 'Recurring_Deposit__c') {
            Recurring_Deposit__c rd = [SELECT Id, Source_Account__c, Maturity_Amount__c, Maturity_Date__c, Status__c FROM Recurring_Deposit__c WHERE Id = :depositId FOR UPDATE];
            sourceAccountId = rd.Source_Account__c; maturityAmount = rd.Maturity_Amount__c; maturityDate = rd.Maturity_Date__c; status = rd.Status__c; deposit = rd;
        } else {
            throw new BankingException('Record is not a deposit.');
        }
        if (status != 'Active' && status != 'Maturity Review') {
            throw new BankingException('This deposit is not eligible for maturity processing.');
        }
        if (maturityDate > Date.today()) {
            throw new BankingException('This deposit has not reached its maturity date.');
        }
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_DEPOSIT_MATURITY;
        h.idempotencyKey = 'MAT-' + depositId;
        h.toAccountId = sourceAccountId;
        h.amount = maturityAmount;
        h.sourceChannel = BankingConstants.CHANNEL_BRANCH;
        h.description = 'Deposit maturity (simulated)';
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debitGl(BankingConstants.GL_DEPOSITS, maturityAmount, h.description),
            LedgerService.credit(sourceAccountId, maturityAmount, h.description)
        };
        TransactionService.Result r = TransactionService.post(h, legs);
        if (!r.duplicate) {
            deposit.put('Status__c', 'Matured');
            deposit.put('Maturity_Transaction__c', r.transactionId);
            update deposit;
            AuditService.log('DEPOSIT_MATURED', objName, depositId, 'Maturity credited ' + maturityAmount, 'Info');
        }
        return r;
    }
}
