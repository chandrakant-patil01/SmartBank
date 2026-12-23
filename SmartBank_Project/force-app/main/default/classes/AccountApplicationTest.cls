@IsTest
private class AccountApplicationTest {

    @IsTest
    static void approvalCreatesExactlyOneActiveAccount() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Gamma');
        TestDataFactory.verifiedKyc(c.Id);
        Account_Application__c app = AccountApplicationService.submit(c.Id, 'Savings', br.Id, 'Nominee', 'Spouse', true);
        User emp = TestDataFactory.staffUser('SmartBank_Employee');

        Test.startTest();
        System.runAs(emp) {
            app.Status__c = 'Under Review';
            update app;
            app.Status__c = 'Approved';
            update app;
        }
        Test.stopTest();

        List<Bank_Account__c> accounts = [SELECT Id, Account_Number__c, Status__c, Is_Default__c, Application_Key__c FROM Bank_Account__c WHERE Customer__c = :c.Id];
        Assert.areEqual(1, accounts.size());
        Assert.areEqual('Active', accounts[0].Status__c);
        Assert.areEqual(12, accounts[0].Account_Number__c.length());
        Assert.isTrue(accounts[0].Is_Default__c, 'First account becomes default');
        Assert.areEqual(accounts[0].Id, [SELECT Created_Bank_Account__c FROM Account_Application__c WHERE Id = :app.Id].Created_Bank_Account__c);

        // idempotent: calling the creation service again does not create a duplicate
        Map<Id, Id> again = AccountApplicationService.createAccountsForApproved(new Set<Id>{ app.Id });
        Assert.isTrue(again.isEmpty());
        Assert.areEqual(1, [SELECT COUNT() FROM Bank_Account__c WHERE Customer__c = :c.Id]);

        String deliveryKey = 'APP-APPROVED:' + app.Id;
        Assert.areEqual(1, [SELECT COUNT() FROM Notification__c WHERE Delivery_Key__c = :deliveryKey]);
        Assert.isTrue([SELECT COUNT() FROM Audit_Log__c WHERE Action__c = 'ACCOUNT_ACTIVATED'] >= 1);
    }

    @IsTest
    static void approvalWithoutVerifiedKycIsBlocked() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Gamma');
        Account_Application__c app = AccountApplicationService.submit(c.Id, 'Savings', br.Id, null, null, true);
        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        System.runAs(emp) {
            app.Status__c = 'Approved';
            Database.SaveResult sr = Database.update(app, false);
            Assert.isFalse(sr.isSuccess());
            Assert.isTrue(sr.getErrors()[0].getMessage().contains('KYC'));
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Bank_Account__c WHERE Customer__c = :c.Id]);
    }

    @IsTest
    static void userWithoutReviewPermissionCannotApprove() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Gamma');
        TestDataFactory.verifiedKyc(c.Id);
        Account_Application__c app = AccountApplicationService.submit(c.Id, 'Savings', br.Id, null, null, true);
        System.runAs(TestDataFactory.plainUser()) {
            app.Status__c = 'Approved';
            Assert.isFalse(Database.update(app, false).isSuccess());
        }
    }

    @IsTest
    static void invalidStatusTransitionIsRejected() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Gamma');
        Account_Application__c app = AccountApplicationService.submit(c.Id, 'Savings', br.Id, null, null, true);
        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        System.runAs(emp) {
            app.Status__c = 'Rejected';
            app.Review_Notes__c = 'Incomplete';
            update app;
            app.Status__c = 'Submitted';
            Assert.isFalse(Database.update(app, false).isSuccess(), 'Rejected is terminal');
        }
    }

    @IsTest
    static void rejectionRequiresNotes() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Gamma');
        Account_Application__c app = AccountApplicationService.submit(c.Id, 'Savings', br.Id, null, null, true);
        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        System.runAs(emp) {
            app.Status__c = 'Rejected';
            Assert.isFalse(Database.update(app, false).isSuccess());
        }
    }

    @IsTest
    static void existingAccountSameBranchAndTypeBlocksNewApplication() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Dup');
        TestDataFactory.account(c.Id, br.Id, 0);
        try {
            AccountApplicationService.submit(c.Id, 'Savings', br.Id, null, null, true);
            Assert.fail('Expected existing-account rejection');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('already have'));
        }
        Assert.isNotNull(AccountApplicationService.submit(c.Id, 'Current', br.Id, null, null, true));
    }

    @IsTest
    static void newBeneficiaryIsActiveImmediately() {
        Contact c = TestDataFactory.customer('Ben');
        Beneficiary__c b = BeneficiaryService.add(c.Id, 'Vendor', 'Bank', '123456789012', 'ABCD0123456', 'NEFT');
        Assert.areEqual('Active', [SELECT Status__c FROM Beneficiary__c WHERE Id = :b.Id].Status__c);
    }

    @IsTest
    static void duplicateOpenApplicationAndMissingDeclarationAreRejected() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Gamma');
        AccountApplicationService.submit(c.Id, 'Savings', br.Id, null, null, true);
        try {
            AccountApplicationService.submit(c.Id, 'Savings', br.Id, null, null, true);
            Assert.fail('Expected duplicate rejection');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('open'));
        }
        try {
            AccountApplicationService.submit(c.Id, 'Current', br.Id, null, null, false);
            Assert.fail('Expected declaration rejection');
        } catch (BankingException e) {
            Assert.isTrue(e.getMessage().contains('declaration'));
        }
    }

    @IsTest
    static void bulkApprovalCreatesUniqueAccounts() {
        Bank_Branch__c br = TestDataFactory.branch();
        List<Contact> contacts = new List<Contact>();
        for (Integer i = 0; i < 5; i++) {
            contacts.add(new Contact(LastName = 'Bulk' + i, Email = 'bulk' + i + '@example.com'));
        }
        insert contacts;
        List<Account_Application__c> apps = new List<Account_Application__c>();
        List<KYC_Document__c> kycs = new List<KYC_Document__c>();
        for (Contact c : contacts) {
            apps.add(new Account_Application__c(Customer__c = c.Id, Account_Type__c = 'Savings', Branch__c = br.Id, Status__c = 'Submitted', Declaration_Accepted__c = true));
            kycs.add(new KYC_Document__c(Customer__c = c.Id, Document_Type__c = 'Identity Proof', Status__c = 'Verified'));
        }
        insert apps;
        insert kycs;
        User emp = TestDataFactory.staffUser('SmartBank_Employee');
        System.runAs(emp) {
            for (Account_Application__c a : apps) {
                a.Status__c = 'Approved';
            }
            update apps;
        }
        List<Bank_Account__c> accounts = [SELECT Account_Number__c FROM Bank_Account__c];
        Assert.areEqual(5, accounts.size());
        Set<String> numbers = new Set<String>();
        for (Bank_Account__c a : accounts) {
            numbers.add(a.Account_Number__c);
        }
        Assert.areEqual(5, numbers.size(), 'Account numbers are unique');
    }
}
