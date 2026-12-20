// SmartBank TEST DATA - STEP 2c: bill payments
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

// bill payments
BillPaymentService.pay(cs.get('aarav.sharma@example.com').Id, aarav.Id, 'Electricity', 'City Power', 'CP-100245', 1840.50, 'td-bill1-' + run);
BillPaymentService.pay(cs.get('priya.nair@example.com').Id, priya.Id, 'Mobile', 'Demo Telecom', '9000000001', 399, 'td-bill2-' + run);
BillPaymentService.pay(cs.get('rohan.mehta@example.com').Id, rohan.Id, 'Internet', 'FiberNet', 'FN-7781', 1180, 'td-bill3-' + run);
System.debug('Step 2c done.');
