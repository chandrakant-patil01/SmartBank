public without sharing class LoanTriggerHandler {

    private static final Map<String, Set<String>> ALLOWED = new Map<String, Set<String>>{
        'Draft' => new Set<String>{ 'Submitted' },
        'Submitted' => new Set<String>{ 'Under Review', 'Rejected' },
        'Under Review' => new Set<String>{ 'Approved', 'Rejected' },
        'Approved' => new Set<String>{ 'Disbursed' },
        'Disbursed' => new Set<String>{ 'Closed' }
    };
    private static final Set<String> STAFF_ONLY = new Set<String>{ 'Under Review', 'Approved', 'Rejected' };

    public static void beforeUpdate(List<Loan__c> newList, Map<Id, Loan__c> oldMap) {
        StatusTransitions.validate(newList, oldMap, 'Status__c', ALLOWED);
        Boolean canReview = BankingConstants.hasPermission(BankingConstants.PERM_REVIEW);
        Boolean canManage = BankingConstants.hasPermission(BankingConstants.PERM_MANAGER);
        Decimal managerThreshold = BankingPolicyService.get('MANAGER_APPROVAL_LOAN_AMOUNT');

        for (Loan__c loan : newList) {
            if (loan.Status__c == oldMap.get(loan.Id).Status__c) {
                continue;
            }
            if (STAFF_ONLY.contains(loan.Status__c) && !canReview) {
                loan.Status__c.addError('You are not authorised to set this loan status.');
                continue;
            }
            if (loan.Status__c == 'Approved') {
                if (managerThreshold != null && loan.Principal_Amount__c != null && loan.Principal_Amount__c >= managerThreshold && !canManage) {
                    loan.Status__c.addError('Loans of this size need manager-level approval.');
                    continue;
                }
                if (loan.EMI_Amount__c == null && loan.Principal_Amount__c != null && loan.Tenure_Months__c != null) {
                    loan.EMI_Amount__c = LoanService.calculateEmi(loan.Principal_Amount__c, loan.Annual_Interest_Rate__c, loan.Tenure_Months__c.intValue());
                }
            }
        }
    }
}
