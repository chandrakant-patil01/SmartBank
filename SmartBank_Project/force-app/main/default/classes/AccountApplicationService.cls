/**
 * Account application lifecycle. A Bank_Account__c is created exactly once per approved application:
 *  - Application_Key__c (= application Id) is unique on Bank_Account__c
 *  - Account_Application__c.Created_Bank_Account__c is checked/set under a row lock
 */
public without sharing class AccountApplicationService {

    private static final Set<String> OPEN_STATUSES = new Set<String>{ 'Submitted', 'Under Review', 'On Hold' };

    /** Customer submits an application (Draft is skipped: it is created as Submitted). */
    public static Account_Application__c submit(Id customerId, String accountType, Id branchId, String nomineeName, String nomineeRelationship, Boolean declarationAccepted) {
        if (String.isBlank(accountType) || (accountType != 'Savings' && accountType != 'Current')) {
            throw new BankingException('Please choose a valid account type.');
        }
        if (branchId == null) {
            throw new BankingException('Please choose a branch.');
        }
        if (declarationAccepted != true) {
            throw new BankingException('You must accept the declaration to apply.');
        }
        List<Bank_Branch__c> branches = [SELECT Id FROM Bank_Branch__c WHERE Id = :branchId AND Active__c = true LIMIT 1];
        if (branches.isEmpty()) {
            throw new BankingException('The selected branch is not available.');
        }
        Integer existingAccounts = [
            SELECT COUNT() FROM Bank_Account__c
            WHERE Customer__c = :customerId AND Branch__c = :branchId AND Account_Type__c = :accountType AND Status__c != 'Closed'
        ];
        if (existingAccounts > 0) {
            throw new BankingException('You already have a ' + accountType + ' account at this branch. Choose a different branch or account type.');
        }
        Integer openCount = [
            SELECT COUNT() FROM Account_Application__c
            WHERE Customer__c = :customerId AND Account_Type__c = :accountType AND Status__c IN :OPEN_STATUSES
        ];
        if (openCount > 0) {
            throw new BankingException('You already have an open ' + accountType + ' account application.');
        }
        Account_Application__c app = new Account_Application__c(
            Customer__c = customerId,
            Account_Type__c = accountType,
            Branch__c = branchId,
            Status__c = 'Submitted',
            Nominee_Name__c = nomineeName,
            Nominee_Relationship__c = nomineeRelationship,
            Declaration_Accepted__c = true
        );
        insert app;
        AuditService.log('APPLICATION_SUBMITTED', 'Account_Application__c', app.Id, accountType + ' application submitted', 'Info');
        StaffAlertService.notifyStaff('New account application', accountType + ' account application is waiting for KYC review.', app.Id, false);
        return app;
    }

    /**
     * Creates the Bank_Account__c for each approved application that does not have one yet.
     * Safe to call repeatedly / concurrently. Returns application Id -> bank account Id for newly created accounts.
     */
    public static Map<Id, Id> createAccountsForApproved(Set<Id> applicationIds) {
        Map<Id, Id> created = new Map<Id, Id>();
        if (applicationIds == null || applicationIds.isEmpty()) {
            return created;
        }
        List<Account_Application__c> apps = [
            SELECT Id, Customer__c, Account_Type__c, Branch__c, Status__c, Created_Bank_Account__c
            FROM Account_Application__c
            WHERE Id IN :applicationIds AND Status__c = 'Approved' AND Created_Bank_Account__c = null
            FOR UPDATE
        ];
        if (apps.isEmpty()) {
            return created;
        }

        Set<String> keys = new Set<String>();
        for (Account_Application__c a : apps) {
            keys.add(String.valueOf(a.Id));
        }
        Map<String, Bank_Account__c> existingByKey = new Map<String, Bank_Account__c>();
        for (Bank_Account__c b : [SELECT Id, Application_Key__c FROM Bank_Account__c WHERE Application_Key__c IN :keys]) {
            existingByKey.put(b.Application_Key__c, b);
        }

        Set<Id> customerIds = new Set<Id>();
        for (Account_Application__c a : apps) {
            customerIds.add(a.Customer__c);
        }
        Set<Id> customersWithAccounts = new Set<Id>();
        for (Bank_Account__c b : [SELECT Customer__c FROM Bank_Account__c WHERE Customer__c IN :customerIds AND Status__c != 'Closed']) {
            customersWithAccounts.add(b.Customer__c);
        }

        List<Account_Application__c> needAccount = new List<Account_Application__c>();
        for (Account_Application__c a : apps) {
            if (!existingByKey.containsKey(String.valueOf(a.Id))) {
                needAccount.add(a);
            }
        }
        List<String> numbers = AccountNumberService.generate(needAccount.size());
        List<Bank_Account__c> newAccounts = new List<Bank_Account__c>();
        Set<Id> firstForCustomer = new Set<Id>();
        for (Integer i = 0; i < needAccount.size(); i++) {
            Account_Application__c a = needAccount[i];
            Boolean makeDefault = !customersWithAccounts.contains(a.Customer__c) && !firstForCustomer.contains(a.Customer__c);
            firstForCustomer.add(a.Customer__c);
            newAccounts.add(new Bank_Account__c(
                Name = a.Account_Type__c + ' - ' + MaskingUtil.maskAccount(numbers[i]),
                Account_Number__c = numbers[i],
                Customer__c = a.Customer__c,
                Account_Type__c = a.Account_Type__c,
                Branch__c = a.Branch__c,
                Status__c = 'Active',
                Opening_Date__c = Date.today(),
                Currency_Code__c = 'INR',
                Application_Key__c = String.valueOf(a.Id),
                Is_Default__c = makeDefault
            ));
        }
        if (!newAccounts.isEmpty()) {
            insert newAccounts;
            for (Bank_Account__c b : newAccounts) {
                existingByKey.put(b.Application_Key__c, b);
            }
        }

        List<Account_Application__c> links = new List<Account_Application__c>();
        List<Audit_Log__c> audits = new List<Audit_Log__c>();
        for (Account_Application__c a : apps) {
            Bank_Account__c acc = existingByKey.get(String.valueOf(a.Id));
            links.add(new Account_Application__c(Id = a.Id, Created_Bank_Account__c = acc.Id));
            created.put(a.Id, acc.Id);
            audits.add(AuditService.build('ACCOUNT_ACTIVATED', 'Bank_Account__c', acc.Id, 'Account created from approved application ' + a.Id, 'Info'));
        }
        update links;
        AuditService.insertAll(audits);
        return created;
    }
}
