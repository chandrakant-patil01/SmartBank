// SmartBank TEST DATA - STEP 4: cards, cheque books, a notification
// Run after the previous step, as SmartBank_Admin. Kept in separate scripts to stay within the 100-SOQL limit of Execute Anonymous.
String run = String.valueOf(System.now().getTime());
Map<String, Contact> cs = new Map<String, Contact>();
for (Contact c : [SELECT Id, Email FROM Contact WHERE Email LIKE '%@example.com' AND Account.Name = 'SmartBank Customers']) { cs.put(c.Email, c); }
Map<String, Bank_Account__c> acc = new Map<String, Bank_Account__c>();
for (Bank_Account__c b : [SELECT Id, Customer__r.Email FROM Bank_Account__c WHERE Status__c = 'Active' AND Customer__r.Email IN :cs.keySet()]) { acc.put(b.Customer__r.Email, b); }
if (acc.size() < 5) { System.debug(LoggingLevel.ERROR, 'Run steps 1 and 2 first.'); return; }
Id priyaC = cs.get('priya.nair@example.com').Id;       Id priyaA = acc.get('priya.nair@example.com').Id;
Id rohanC = cs.get('rohan.mehta@example.com').Id;      Id rohanA = acc.get('rohan.mehta@example.com').Id;
Id snehaC = cs.get('sneha.iyer@example.com').Id;       Id snehaA = acc.get('sneha.iyer@example.com').Id;
Id aaravC = cs.get('aarav.sharma@example.com').Id;     Id aaravA = acc.get('aarav.sharma@example.com').Id;
Id vikramC = cs.get('vikram.singh@example.com').Id;    Id vikramA = acc.get('vikram.singh@example.com').Id;

// loans: Rohan - applied, approved, disbursed; Sneha - applied only (for the staff to review); Vikram - applied and rejected
Loan__c l1 = LoanService.apply(rohanC, rohanA, 'Personal', 200000, 24);
l1.Status__c = 'Under Review'; update l1;
l1.Status__c = 'Approved'; update l1;
LoanService.disburse(l1.Id);
LoanService.apply(snehaC, snehaA, 'Education', 150000, 36);
Loan__c l3 = LoanService.apply(vikramC, vikramA, 'Vehicle', 90000, 18);
l3.Status__c = 'Under Review'; update l3;
l3.Status__c = 'Rejected'; update l3;

// cards: Aarav (issued + activated), Priya (issued, waiting activation)
Bank_Card__c card1 = CardService.requestCard(aaravC, aaravA);
Bank_Card__c card2 = CardService.requestCard(priyaC, priyaA);
if ([SELECT Status__c FROM Bank_Card__c WHERE Id = :card1.Id].Status__c == 'Issued') { CardService.activate(aaravC, card1.Id); }

// cheque book: Aarav requests, employee issues; Sneha requests and leaves it Requested (staff queue demo)
Cheque_Book__c cb1 = ChequeService.requestBook(aaravC, aaravA, 10);
ChequeService.issueChequeBook(cb1.Id);
ChequeService.requestBook(snehaC, snehaA, 25);

// a manual notification
insert NotificationService.build(aaravC, 'Welcome to SmartBank (demo)', 'Your demo data is loaded. No real money moves.', 'In-App', null, 'TD-WELCOME-' + aaravC);
System.debug('Step 3 done. Loans: ' + [SELECT COUNT() FROM Loan__c] + ', FDs: ' + [SELECT COUNT() FROM Fixed_Deposit__c] + ', RDs: ' + [SELECT COUNT() FROM Recurring_Deposit__c] + ', Cards: ' + [SELECT COUNT() FROM Bank_Card__c]);
