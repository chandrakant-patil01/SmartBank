public without sharing class AccountApplicationTriggerHandler {

    private static final Map<String, Set<String>> ALLOWED = new Map<String, Set<String>>{
        'Draft' => new Set<String>{ 'Submitted', 'Cancelled' },
        'Submitted' => new Set<String>{ 'Under Review', 'Approved', 'Rejected', 'On Hold', 'Cancelled' },
        'Under Review' => new Set<String>{ 'Approved', 'Rejected', 'On Hold', 'Cancelled' },
        'On Hold' => new Set<String>{ 'Under Review', 'Approved', 'Rejected', 'Cancelled' }
    };
    private static final Set<String> STAFF_ONLY = new Set<String>{ 'Under Review', 'Approved', 'Rejected', 'On Hold' };

    public static void beforeUpdate(List<Account_Application__c> newList, Map<Id, Account_Application__c> oldMap) {
        StatusTransitions.validate(newList, oldMap, 'Status__c', ALLOWED);

        Boolean canReview = BankingConstants.hasPermission(BankingConstants.PERM_REVIEW);
        Boolean canManage = BankingConstants.hasPermission(BankingConstants.PERM_MANAGER);

        List<Account_Application__c> approving = new List<Account_Application__c>();
        Set<Id> customerIds = new Set<Id>();
        for (Account_Application__c app : newList) {
            Account_Application__c old = oldMap.get(app.Id);
            if (app.Customer__c != old.Customer__c) {
                app.Customer__c.addError('Customer cannot be changed on an application.');
            }
            if (app.Status__c == old.Status__c) {
                continue;
            }
            if (STAFF_ONLY.contains(app.Status__c) && !canReview) {
                app.Status__c.addError('You are not authorised to set this status.');
                continue;
            }
            if (app.Status__c == 'Approved') {
                if (app.Requires_Manager_Approval__c && !canManage) {
                    app.Status__c.addError('This application requires manager-level approval.');
                    continue;
                }
                approving.add(app);
                customerIds.add(app.Customer__c);
            }
        }
        if (approving.isEmpty()) {
            return;
        }
        Set<Id> verified = new Set<Id>();
        for (KYC_Document__c k : [SELECT Customer__c FROM KYC_Document__c WHERE Customer__c IN :customerIds AND Status__c = 'Verified']) {
            verified.add(k.Customer__c);
        }
        for (Account_Application__c app : approving) {
            if (!verified.contains(app.Customer__c)) {
                app.Status__c.addError('The customer has no verified KYC document. Verify KYC before approving.');
            }
        }
    }

    public static void afterUpdate(List<Account_Application__c> newList, Map<Id, Account_Application__c> oldMap) {
        Set<Id> approvedIds = new Set<Id>();
        for (Account_Application__c app : newList) {
            if (app.Status__c == 'Approved' && oldMap.get(app.Id).Status__c != 'Approved') {
                approvedIds.add(app.Id);
            }
        }
        if (approvedIds.isEmpty()) {
            return;
        }
        // Idempotent: creates an account only for approved applications that do not have one yet.
        Map<Id, Id> created = AccountApplicationService.createAccountsForApproved(approvedIds);
        if (!created.isEmpty() && Limits.getQueueableJobs() < Limits.getLimitQueueableJobs()) {
            // One consolidated post-commit job for the whole batch of approvals.
            System.enqueueJob(new ApplicationFollowUpQueueable(created.keySet()));
        }
    }
}
