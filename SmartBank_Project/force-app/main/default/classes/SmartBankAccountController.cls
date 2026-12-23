public with sharing class SmartBankAccountController {

    public class AccountView {
        @AuraEnabled public Id id;
        @AuraEnabled public String label;
        @AuraEnabled public String maskedNumber;
        @AuraEnabled public String accountType;
        @AuraEnabled public String status;
        @AuraEnabled public String branchName;
        @AuraEnabled public Decimal ledgerBalance;
        @AuraEnabled public Decimal availableBalance;
        @AuraEnabled public Boolean isDefault;
    }

    public class DestinationOption {
        @AuraEnabled public String label;
        @AuraEnabled public String accountNumber;
        @AuraEnabled public Id accountId;
    }

    /** Simulation only: lists every active SmartBank account as "Name - Account number" for the transfer screen. */
    @AuraEnabled(cacheable=false)
    public static List<DestinationOption> getDestinationAccounts() {
        try {
            CustomerContext.requireContactId();
            List<DestinationOption> out = new List<DestinationOption>();
            for (Bank_Account__c a : new DestinationReader().read()) {
                DestinationOption o = new DestinationOption();
                o.accountId = a.Id;
                o.accountNumber = a.Account_Number__c;
                o.label = a.Account_Type__c + ' - ' + (a.Customer__r == null ? '' : a.Customer__r.Name) + ' - ' + a.Account_Number__c;
                out.add(o);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    private without sharing class DestinationReader {
        List<Bank_Account__c> read() {
            return [
                SELECT Id, Account_Type__c, Customer__r.Name, Account_Number__c FROM Bank_Account__c
                WHERE Status__c = 'Active' AND Account_Number__c != null
                ORDER BY Customer__r.Name ASC, Account_Type__c ASC LIMIT 500
            ];
        }
    }

    @AuraEnabled(cacheable=false)
    public static List<AccountView> getMyAccounts() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<AccountView> views = new List<AccountView>();
            for (Bank_Account__c a : [
                SELECT Id, Name, Account_Number__c, Account_Type__c, Status__c, Ledger_Balance__c, Available_Balance__c,
                       Is_Default__c, Branch__r.Name
                FROM Bank_Account__c
                WHERE Customer__c = :contactId
                WITH USER_MODE
                ORDER BY Is_Default__c DESC, CreatedDate ASC
            ]) {
                AccountView v = new AccountView();
                v.id = a.Id;
                v.label = a.Name;
                v.maskedNumber = MaskingUtil.maskAccount(a.Account_Number__c);
                v.accountType = a.Account_Type__c;
                v.status = a.Status__c;
                v.branchName = a.Branch__r == null ? null : a.Branch__r.Name;
                v.ledgerBalance = a.Ledger_Balance__c;
                v.availableBalance = a.Available_Balance__c;
                v.isDefault = a.Is_Default__c;
                views.add(v);
            }
            return views;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static void setDefaultAccount(Id accountId) {
        try {
            BankAccountService.setDefault(CustomerContext.requireContactId(), accountId);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
