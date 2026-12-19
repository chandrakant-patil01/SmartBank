public with sharing class LoanController {

    public class LoanView {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String loanType;
        @AuraEnabled public String status;
        @AuraEnabled public Decimal principal;
        @AuraEnabled public Decimal rate;
        @AuraEnabled public Decimal tenure;
        @AuraEnabled public Decimal emi;
        @AuraEnabled public Decimal outstanding;
        @AuraEnabled public Decimal paidInstallments;
        @AuraEnabled public Date nextDue;
        @AuraEnabled public Boolean overdue;
        @AuraEnabled public Boolean canRepay;
    }

    @AuraEnabled
    public static List<LoanView> getMyLoans() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<LoanView> out = new List<LoanView>();
            for (Loan__c l : [
                SELECT Id, Name, Loan_Type__c, Status__c, Principal_Amount__c, Annual_Interest_Rate__c, Tenure_Months__c,
                       EMI_Amount__c, Outstanding_Amount__c, Paid_Installments__c, Next_Due_Date__c, Is_Overdue__c
                FROM Loan__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 50
            ]) {
                LoanView v = new LoanView();
                v.id = l.Id;
                v.name = l.Name;
                v.loanType = l.Loan_Type__c;
                v.status = l.Status__c;
                v.principal = l.Principal_Amount__c;
                v.rate = l.Annual_Interest_Rate__c;
                v.tenure = l.Tenure_Months__c;
                v.emi = l.EMI_Amount__c;
                v.outstanding = l.Outstanding_Amount__c;
                v.paidInstallments = l.Paid_Installments__c;
                v.nextDue = l.Next_Due_Date__c;
                v.overdue = l.Is_Overdue__c;
                v.canRepay = l.Status__c == 'Disbursed';
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Map<String, Object> previewEmi(String loanType, Decimal principal, Integer months) {
        try {
            Decimal rate = LoanService.productRate(loanType);
            Decimal emi = LoanService.calculateEmi(principal, rate, months);
            return new Map<String, Object>{ 'rate' => rate, 'emi' => emi, 'totalPayable' => (emi * months).setScale(2, RoundingMode.HALF_EVEN) };
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id applyForLoan(Id accountId, String loanType, Decimal principal, Integer months) {
        try {
            return LoanService.apply(CustomerContext.requireContactId(), accountId, loanType, principal, months).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static List<LoanService.Installment> getSchedule(Id loanId) {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<Loan__c> rows = [
                SELECT Principal_Amount__c, Annual_Interest_Rate__c, Tenure_Months__c, Disbursed_Date__c
                FROM Loan__c WHERE Id = :loanId AND Customer__c = :contactId WITH USER_MODE
            ];
            if (rows.isEmpty()) {
                throw new BankingException('The selected loan is not available.');
            }
            Loan__c l = rows[0];
            Date first = (l.Disbursed_Date__c == null ? Date.today() : l.Disbursed_Date__c).addMonths(1);
            return LoanService.buildSchedule(l.Principal_Amount__c, l.Annual_Interest_Rate__c, l.Tenure_Months__c.intValue(), first);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static TransactionController.TransferReceipt repayEmi(Id loanId) {
        try {
            return TransactionController.toReceipt(LoanService.repayNextEmi(loanId, CustomerContext.requireContactId()));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
