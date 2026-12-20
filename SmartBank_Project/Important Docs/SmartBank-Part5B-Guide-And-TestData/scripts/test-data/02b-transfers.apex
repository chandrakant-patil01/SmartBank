// SmartBank TEST DATA - STEP 2b: internal transfers, NEFT and UPI to a beneficiary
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

// internal transfers (customer channel)
TransferService.TransferRequest t1 = new TransferService.TransferRequest();
t1.fromAccountId = aarav.Id; t1.mode = 'INTERNAL'; t1.toAccountNumber = priya.Account_Number__c; t1.amount = 1500; t1.remarks = 'Dinner split'; t1.idempotencyKey = 'td-t1-' + run;
TransferService.submit(cs.get('aarav.sharma@example.com').Id, t1, BankingConstants.CHANNEL_PORTAL);
TransferService.TransferRequest t2 = new TransferService.TransferRequest();
t2.fromAccountId = rohan.Id; t2.mode = 'INTERNAL'; t2.toAccountNumber = sneha.Account_Number__c; t2.amount = 12000; t2.remarks = 'Invoice 1042'; t2.idempotencyKey = 'td-t2-' + run;
TransferService.submit(cs.get('rohan.mehta@example.com').Id, t2, BankingConstants.CHANNEL_PORTAL);

// beneficiary (external bank, made active so it can be used immediately in a demo)
Id aaravId = cs.get('aarav.sharma@example.com').Id;
Beneficiary__c ben;
List<Beneficiary__c> existing = [SELECT Id FROM Beneficiary__c WHERE Customer__c = :aaravId AND Account_Number__c = '123456789012' LIMIT 1];
if (existing.isEmpty()) {
    ben = BeneficiaryService.add(aaravId, 'Landlord - R. Kulkarni', 'Demo Other Bank', '123456789012', 'DEMO0001234', 'NEFT');
} else { ben = existing[0]; }
ben.Status__c = 'Active';
ben.Activation_Date__c = System.now().addDays(-2);
update ben;
TransferService.TransferRequest t3 = new TransferService.TransferRequest();
t3.fromAccountId = aarav.Id; t3.mode = 'NEFT'; t3.beneficiaryId = ben.Id; t3.amount = 8000; t3.remarks = 'Rent'; t3.idempotencyKey = 'td-t3-' + run;
TransferService.submit(aaravId, t3, BankingConstants.CHANNEL_PORTAL);
TransferService.TransferRequest t4 = new TransferService.TransferRequest();
t4.fromAccountId = aarav.Id; t4.mode = 'UPI'; t4.beneficiaryId = ben.Id; t4.amount = 450; t4.remarks = 'UPI test'; t4.idempotencyKey = 'td-t4-' + run;
TransferService.submit(aaravId, t4, BankingConstants.CHANNEL_PORTAL);
System.debug('Step 2b done.');
