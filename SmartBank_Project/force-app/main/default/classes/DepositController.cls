public with sharing class DepositController {

    public class DepositView {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String kind;          // FD or RD
        @AuraEnabled public String status;
        @AuraEnabled public Decimal amount;       // FD principal or RD monthly installment
        @AuraEnabled public Decimal rate;
        @AuraEnabled public Decimal tenure;
        @AuraEnabled public Date startDate;
        @AuraEnabled public Date maturityDate;
        @AuraEnabled public Decimal maturityAmount;
        @AuraEnabled public Decimal installmentsPaid;
        @AuraEnabled public Boolean canPayInstallment;
    }

    @AuraEnabled
    public static List<DepositView> getMyDeposits() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<DepositView> out = new List<DepositView>();
            for (Fixed_Deposit__c f : [
                SELECT Id, Name, Status__c, Principal_Amount__c, Annual_Interest_Rate__c, Tenure_Months__c, Start_Date__c, Maturity_Date__c, Maturity_Amount__c
                FROM Fixed_Deposit__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 100
            ]) {
                DepositView v = new DepositView();
                v.id = f.Id; v.name = f.Name; v.kind = 'FD'; v.status = f.Status__c; v.amount = f.Principal_Amount__c;
                v.rate = f.Annual_Interest_Rate__c; v.tenure = f.Tenure_Months__c; v.startDate = f.Start_Date__c;
                v.maturityDate = f.Maturity_Date__c; v.maturityAmount = f.Maturity_Amount__c; v.canPayInstallment = false;
                out.add(v);
            }
            for (Recurring_Deposit__c r : [
                SELECT Id, Name, Status__c, Monthly_Installment__c, Annual_Interest_Rate__c, Tenure_Months__c, Installments_Paid__c, Start_Date__c, Maturity_Date__c, Maturity_Amount__c
                FROM Recurring_Deposit__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 100
            ]) {
                DepositView v = new DepositView();
                v.id = r.Id; v.name = r.Name; v.kind = 'RD'; v.status = r.Status__c; v.amount = r.Monthly_Installment__c;
                v.rate = r.Annual_Interest_Rate__c; v.tenure = r.Tenure_Months__c; v.startDate = r.Start_Date__c;
                v.maturityDate = r.Maturity_Date__c; v.maturityAmount = r.Maturity_Amount__c; v.installmentsPaid = r.Installments_Paid__c;
                v.canPayInstallment = r.Status__c == 'Active' && (r.Installments_Paid__c == null || r.Installments_Paid__c < r.Tenure_Months__c);
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Map<String, Object> preview(String kind, Decimal amount, Integer months) {
        try {
            Boolean isFd = kind == 'FD';
            Decimal rate = BankingPolicyService.get(isFd ? 'FD_ANNUAL_RATE' : 'RD_ANNUAL_RATE');
            Decimal maturity = isFd ? DepositProductService.fdMaturityAmount(amount, rate, months)
                                    : DepositProductService.rdMaturityAmount(amount, rate, months);
            return new Map<String, Object>{ 'rate' => rate, 'maturityAmount' => maturity };
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id openFixedDeposit(Id accountId, Decimal principal, Integer months, String requestKey) {
        try {
            return DepositProductService.openFixedDeposit(CustomerContext.requireContactId(), accountId, principal, months, requestKey).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id openRecurringDeposit(Id accountId, Decimal monthly, Integer months) {
        try {
            return DepositProductService.openRecurringDeposit(CustomerContext.requireContactId(), accountId, monthly, months).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static TransactionController.TransferReceipt payRdInstallment(Id depositId) {
        try {
            return TransactionController.toReceipt(DepositProductService.payRdInstallment(depositId, CustomerContext.requireContactId()));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
