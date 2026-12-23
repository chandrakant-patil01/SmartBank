public without sharing class BeneficiaryService {

    private static final Pattern IFSC_PATTERN = Pattern.compile('^[A-Z]{4}0[A-Z0-9]{6}$');
    private static final Pattern ACCOUNT_PATTERN = Pattern.compile('^[0-9]{9,18}$');

    public static Beneficiary__c add(Id customerId, String name, String bankName, String accountNumber, String ifsc, String rail) {
        if (String.isBlank(name) || String.isBlank(bankName)) {
            throw new BankingException('Beneficiary name and bank name are required.');
        }
        String acct = accountNumber == null ? '' : accountNumber.trim();
        String code = ifsc == null ? '' : ifsc.trim().toUpperCase();
        if (!ACCOUNT_PATTERN.matcher(acct).matches()) {
            throw new BankingException('Enter a valid account number (9-18 digits).');
        }
        if (!IFSC_PATTERN.matcher(code).matches()) {
            throw new BankingException('Enter a valid IFSC code (for example ABCD0123456).');
        }
        Integer dupes = [
            SELECT COUNT() FROM Beneficiary__c
            WHERE Customer__c = :customerId AND Account_Number__c = :acct AND IFSC_Code__c = :code AND Status__c != 'Inactive'
        ];
        if (dupes > 0) {
            throw new BankingException('This beneficiary already exists.');
        }
        Beneficiary__c b = new Beneficiary__c(
            Name = name.trim().left(80),
            Customer__c = customerId,
            Bank_Name__c = bankName.trim().left(100),
            Account_Number__c = acct,
            IFSC_Code__c = code,
            Preferred_Rail__c = rail,
            Status__c = 'Active',
            Activation_Date__c = System.now()
        );
        // Linked SmartBank account (if the number is one of ours): enables credit to the real simulated account.
        List<Bank_Account__c> ours = [SELECT Id FROM Bank_Account__c WHERE Account_Number__c = :acct AND Status__c = 'Active' LIMIT 1];
        if (!ours.isEmpty()) {
            b.Linked_Bank_Account__c = ours[0].Id;
        }
        insert b;
        return b;
    }

    public static void deactivate(Id customerId, Id beneficiaryId) {
        List<Beneficiary__c> rows = [SELECT Id, Status__c FROM Beneficiary__c WHERE Id = :beneficiaryId AND Customer__c = :customerId];
        if (rows.isEmpty()) {
            throw new BankingException('The selected beneficiary is not available.');
        }
        if (rows[0].Status__c != 'Inactive') {
            rows[0].Status__c = 'Inactive';
            update rows;
        }
    }

    public static void remove(Id customerId, Id beneficiaryId) {
        List<Beneficiary__c> rows = [SELECT Id FROM Beneficiary__c WHERE Id = :beneficiaryId AND Customer__c = :customerId];
        if (rows.isEmpty()) {
            throw new BankingException('The selected beneficiary is not available.');
        }
        delete rows;
    }
}
