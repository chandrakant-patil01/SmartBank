public without sharing class BankAccountTriggerHandler {

    private static final Map<String, Set<String>> ALLOWED = new Map<String, Set<String>>{
        'Pending Activation' => new Set<String>{ 'Active', 'Closed' },
        'Active' => new Set<String>{ 'Frozen', 'Dormant', 'Closed' },
        'Frozen' => new Set<String>{ 'Active', 'Closed' },
        'Dormant' => new Set<String>{ 'Active', 'Frozen', 'Closed' }
    };

    public static void beforeInsert(List<Bank_Account__c> newList) {
        List<Bank_Account__c> needNumber = new List<Bank_Account__c>();
        for (Bank_Account__c a : newList) {
            if (String.isBlank(a.Account_Number__c)) {
                needNumber.add(a);
            }
            if (!FinancialContext.balanceWriteAllowed) {
                a.Ledger_Balance__c = 0;
                a.Available_Balance__c = 0;
            }
            if (a.Opening_Date__c == null) {
                a.Opening_Date__c = Date.today();
            }
        }
        if (!needNumber.isEmpty()) {
            List<String> numbers = AccountNumberService.generate(needNumber.size());
            for (Integer i = 0; i < needNumber.size(); i++) {
                needNumber[i].Account_Number__c = numbers[i];
            }
        }
    }

    public static void beforeUpdate(List<Bank_Account__c> newList, Map<Id, Bank_Account__c> oldMap) {
        StatusTransitions.validate(newList, oldMap, 'Status__c', ALLOWED);
        Boolean canReview = BankingConstants.hasPermission(BankingConstants.PERM_REVIEW);
        for (Bank_Account__c a : newList) {
            Bank_Account__c old = oldMap.get(a.Id);
            if (a.Account_Number__c != old.Account_Number__c) {
                a.Account_Number__c.addError('Account number cannot be changed.');
            }
            if (a.Customer__c != old.Customer__c) {
                a.Customer__c.addError('Account owner cannot be changed.');
            }
            if (a.Opening_Date__c != old.Opening_Date__c) {
                a.Opening_Date__c.addError('Opening date cannot be changed.');
            }
            if (a.Application_Key__c != old.Application_Key__c) {
                a.Application_Key__c.addError('Application key cannot be changed.');
            }
            if (!FinancialContext.balanceWriteAllowed
                && (a.Ledger_Balance__c != old.Ledger_Balance__c || a.Available_Balance__c != old.Available_Balance__c)) {
                a.addError('Balances are maintained by the posting service and cannot be edited directly.');
            }
            if (a.Status__c != old.Status__c) {
                if (!canReview) {
                    a.Status__c.addError('You are not authorised to change the account status.');
                } else if (a.Status__c == 'Closed' && (old.Ledger_Balance__c != 0 || old.Available_Balance__c != 0)) {
                    a.Status__c.addError('An account can only be closed when its balance is zero.');
                }
            }
        }
    }
}
