// SmartBank TEST DATA - STEP 2a: opening cash deposits and one withdrawal
// Run after the previous step, as SmartBank_Admin. Kept in separate scripts to stay within the 100-SOQL limit of Execute Anonymous.
String run = String.valueOf(System.now().getTime());
Map<String, Contact> cs = new Map<String, Contact>();
for (Contact c : [SELECT Id, Email FROM Contact WHERE Email LIKE '%@example.com' AND Account.Name = 'SmartBank Customers']) { cs.put(c.Email, c); }
Map<String, Bank_Account__c> acc = new Map<String, Bank_Account__c>();
for (Bank_Account__c b : [SELECT Id, Account_Number__c, Customer__r.Email FROM Bank_Account__c WHERE Status__c = 'Active' AND Customer__r.Email IN :cs.keySet()]) { acc.put(b.Customer__r.Email, b); }
if (acc.size() < 5) { System.debug(LoggingLevel.ERROR, 'Run step 1 first (found ' + acc.size() + ' accounts).'); return; }

Bank_Account__c aarav = acc.get('aarav.sharma@example.com');
Bank_Account__c priya = acc.get('priya.nair@example.com');
Bank_Account__c rohan = acc.get('rohan.mehta@example.com');
Bank_Account__c sneha = acc.get('sneha.iyer@example.com');
Bank_Account__c vikram = acc.get('vikram.singh@example.com');

// opening deposits (employee cash desk)
Map<Id, Decimal> opening = new Map<Id, Decimal>{ aarav.Id => 50000, priya.Id => 30000, rohan.Id => 100000, sneha.Id => 20000, vikram.Id => 5000 };
for (Id aid : opening.keySet()) {
    CashOperationService.deposit(aid, opening.get(aid), 'TESTDATA-OPENING', 'td-open-' + aid + '-' + run);
}
CashOperationService.withdraw(aarav.Id, 2000, 'TESTDATA-ATM', 'td-wd-' + run);
System.debug('Step 2a done.');
