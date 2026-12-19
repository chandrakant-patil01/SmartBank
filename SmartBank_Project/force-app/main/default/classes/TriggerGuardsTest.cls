@IsTest
private class TriggerGuardsTest {

    @IsTest
    static void accountNumberIsGeneratedAndBalancesStartAtZero() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Delta');
        Bank_Account__c a = new Bank_Account__c(Name = 'S', Customer__c = c.Id, Account_Type__c = 'Savings', Branch__c = br.Id,
            Status__c = 'Active', Ledger_Balance__c = 5000, Available_Balance__c = 5000);
        insert a;
        a = TestDataFactory.reload(a.Id);
        Assert.isTrue(a.Account_Number__c.startsWith('5601'));
        Assert.areEqual(0, a.Ledger_Balance__c);
        Assert.areEqual(0, a.Available_Balance__c);
    }

    @IsTest
    static void protectedAccountFieldsCannotChange() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Delta');
        Contact other = TestDataFactory.customer('Other');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 0);
        Bank_Account__c edit = new Bank_Account__c(Id = a.Id, Account_Number__c = '560100000000');
        Assert.isFalse(Database.update(edit, false).isSuccess());
        edit = new Bank_Account__c(Id = a.Id, Customer__c = other.Id);
        Assert.isFalse(Database.update(edit, false).isSuccess());
    }

    @IsTest
    static void statusChangeNeedsPermissionAndZeroBalanceToClose() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Delta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 100);
        System.runAs(TestDataFactory.plainUser()) {
            Assert.isFalse(Database.update(new Bank_Account__c(Id = a.Id, Status__c = 'Frozen'), false).isSuccess(), 'No permission');
        }
        User mgr = TestDataFactory.staffUser('SmartBank_Manager');
        System.runAs(mgr) {
            BankAccountService.changeStatus(a.Id, 'Frozen', 'Suspicious activity');
            Assert.areEqual('Frozen', TestDataFactory.reload(a.Id).Status__c);
            try {
                BankAccountService.changeStatus(a.Id, 'Closed', 'Customer request');
                Assert.fail('Cannot close with balance');
            } catch (Exception e) {
                Assert.isTrue(e.getMessage().contains('balance is zero'));
            }
            try {
                BankAccountService.changeStatus(a.Id, 'Pending Activation', 'x');
                Assert.fail('Invalid transition');
            } catch (Exception e) {
                Assert.isNotNull(e.getMessage());
            }
        }
        Assert.isTrue([SELECT COUNT() FROM Audit_Log__c WHERE Action__c = 'ACCOUNT_STATUS_CHANGED'] >= 1);
    }

    @IsTest
    static void frozenAccountCannotTransact() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Delta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 100);
        User mgr = TestDataFactory.staffUser('SmartBank_Manager');
        System.runAs(mgr) {
            BankAccountService.changeStatus(a.Id, 'Frozen', 'Review');
            try {
                CashOperationService.deposit(a.Id, 10, 'r', 'frz1');
                Assert.fail('Frozen account must reject postings');
            } catch (BankingException e) {
                Assert.isTrue(e.getMessage().contains('not active'));
            }
        }
    }

    @IsTest
    static void auditLogsAreImmutable() {
        AuditService.log('TEST', 'Contact', null, 'details', 'Info');
        Audit_Log__c log = [SELECT Id FROM Audit_Log__c WHERE Action__c = 'TEST' LIMIT 1];
        log.Details__c = 'changed';
        Assert.isFalse(Database.update(log, false).isSuccess());
        Assert.isFalse(Database.delete(log, false).isSuccess());
    }

    @IsTest
    static void beneficiaryAndChequeTransitionsAreValidated() {
        Bank_Branch__c br = TestDataFactory.branch();
        Contact c = TestDataFactory.customer('Delta');
        Bank_Account__c a = TestDataFactory.account(c.Id, br.Id, 100);
        Beneficiary__c b = BeneficiaryService.add(c.Id, 'Vendor', 'Bank', '123456789012', 'ABCD0123456', 'IMPS');
        BeneficiaryService.deactivate(c.Id, b.Id);
        Assert.areEqual('Inactive', [SELECT Status__c FROM Beneficiary__c WHERE Id = :b.Id].Status__c);

        Cheque__c chq = new Cheque__c(Bank_Account__c = a.Id, Customer__c = c.Id, Cheque_Number__c = '000001', Amount__c = 10, Status__c = 'Requested');
        insert chq;
        Assert.isFalse(Database.update(new Cheque__c(Id = chq.Id, Status__c = 'Cleared'), false).isSuccess(), 'Requested -> Cleared is invalid');
        Assert.isTrue(Database.update(new Cheque__c(Id = chq.Id, Status__c = 'Issued'), false).isSuccess());
    }

    @IsTest
    static void policyServiceUsesOverridesAndDefaults() {
        Assert.areEqual(2.5, BankingPolicyService.chargeForMode('NEFT'));
        BankingPolicyService.overrides.put('NEFT_CHARGE', 9);
        Assert.areEqual(9, BankingPolicyService.chargeForMode('NEFT'));
        Assert.areEqual(0, BankingPolicyService.chargeForMode('INTERNAL'));
        Assert.areEqual('XXXXXXXX1234', MaskingUtil.maskAccount('560100001234'));
    }
}
