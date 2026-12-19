@IsTest
public class TestDataFactory {

    public static Bank_Branch__c branch() {
        Bank_Branch__c b = new Bank_Branch__c(Name = 'Main Branch', Branch_Code__c = 'BR001', IFSC_Code__c = 'SMBK0000001',
            City__c = 'Mumbai', State__c = 'Maharashtra', Active__c = true);
        insert b;
        return b;
    }

    public static Contact customer(String lastName) {
        Contact c = new Contact(LastName = lastName, Email = lastName.toLowerCase() + '@example.com');
        insert c;
        return c;
    }

    public static Bank_Account__c account(Id contactId, Id branchId, Decimal openingBalance) {
        Bank_Account__c a = new Bank_Account__c(Name = 'Savings', Customer__c = contactId, Account_Type__c = 'Savings',
            Branch__c = branchId, Status__c = 'Active');
        insert a;
        if (openingBalance != null && openingBalance > 0) {
            fund(a.Id, openingBalance);
        }
        return reload(a.Id);
    }

    /** Seeds funds through the real posting service so ledger and balance projection stay consistent. */
    public static void fund(Id accountId, Decimal amount) {
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_CASH_DEPOSIT;
        h.idempotencyKey = 'SEED-' + accountId + '-' + String.valueOf(Crypto.getRandomLong());
        h.toAccountId = accountId;
        h.amount = amount;
        h.sourceChannel = BankingConstants.CHANNEL_BRANCH;
        h.notifyCustomers = false;
        TransactionService.post(h, new List<LedgerService.Leg>{
            LedgerService.debitGl(BankingConstants.GL_CASH, amount, 'seed'),
            LedgerService.credit(accountId, amount, 'seed')
        });
    }

    public static Bank_Account__c reload(Id accountId) {
        return [SELECT Id, Name, Account_Number__c, Customer__c, Status__c, Ledger_Balance__c, Available_Balance__c, Is_Default__c, Application_Key__c
                FROM Bank_Account__c WHERE Id = :accountId];
    }

    public static Decimal balance(Id accountId) {
        return reload(accountId).Ledger_Balance__c;
    }

    public static KYC_Document__c verifiedKyc(Id contactId) {
        KYC_Document__c k = new KYC_Document__c(Customer__c = contactId, Document_Type__c = 'Identity Proof',
            Document_Reference_Masked__c = 'XXXX1234', Status__c = 'Verified', Submitted_Date__c = Date.today());
        insert k;
        return k;
    }

    /** A user with NO SmartBank permission sets (for negative tests, independent of who runs the tests). */
    public static User plainUser() {
        return staffUser(null);
    }

    /** Creates an internal user (current profile) holding the given SmartBank permission set. */
    public static User staffUser(String permissionSetName) {
        String uniq = String.valueOf(Math.abs(Crypto.getRandomLong()));
        User u = new User(
            Alias = 's' + uniq.left(6), Email = 'staff' + uniq + '@smartbank.example.com', EmailEncodingKey = 'UTF-8',
            LastName = 'Staff' + uniq.left(6), LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = UserInfo.getProfileId(), TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'staff' + uniq + '@smartbank.example.com');
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert u;
            if (permissionSetName != null) {
                PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = :permissionSetName LIMIT 1];
                insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
            }
        }
        return u;
    }

    public static Account_Application__c application(Id contactId, Id branchId, String status) {
        Account_Application__c a = new Account_Application__c(Customer__c = contactId, Account_Type__c = 'Savings',
            Branch__c = branchId, Status__c = status, Declaration_Accepted__c = true);
        insert a;
        return a;
    }
}
