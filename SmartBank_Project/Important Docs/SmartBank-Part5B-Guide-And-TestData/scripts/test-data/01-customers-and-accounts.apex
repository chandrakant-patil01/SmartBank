// SmartBank TEST DATA - STEP 1 of 3: branches, holder Account, 5 customers, verified KYC, approved applications -> active accounts.
// Run in Execute Anonymous as a user with the SmartBank_Admin permission set (it holds every custom permission needed).
// Safe to re-run: records are matched by branch code / email and skipped if present.

// ---- branches
List<Bank_Branch__c> branches = new List<Bank_Branch__c>{
    new Bank_Branch__c(Name = 'Mumbai Main', Branch_Code__c = 'BR001', IFSC_Code__c = 'SMBK0000001', City__c = 'Mumbai', State__c = 'Maharashtra', Active__c = true),
    new Bank_Branch__c(Name = 'Bengaluru Central', Branch_Code__c = 'BR002', IFSC_Code__c = 'SMBK0000002', City__c = 'Bengaluru', State__c = 'Karnataka', Active__c = true),
    new Bank_Branch__c(Name = 'Delhi Connaught Place', Branch_Code__c = 'BR003', IFSC_Code__c = 'SMBK0000003', City__c = 'New Delhi', State__c = 'Delhi', Active__c = true)
};
upsert branches Branch_Code__c;
Bank_Branch__c mumbai = [SELECT Id FROM Bank_Branch__c WHERE Branch_Code__c = 'BR001' LIMIT 1];
Bank_Branch__c blr = [SELECT Id FROM Bank_Branch__c WHERE Branch_Code__c = 'BR002' LIMIT 1];

// ---- holder account (portal customers' Contacts sit under it). Its OWNER needs a Role - see the guide.
List<Account> holders = [SELECT Id FROM Account WHERE Name = 'SmartBank Customers' LIMIT 1];
Account holder = holders.isEmpty() ? new Account(Name = 'SmartBank Customers') : holders[0];
if (holders.isEmpty()) { insert holder; }

// ---- customers (fake people, example.com addresses)
List<List<String>> people = new List<List<String>>{
    new List<String>{ 'Aarav', 'Sharma',  'aarav.sharma@example.com',  'Savings' },
    new List<String>{ 'Priya', 'Nair',    'priya.nair@example.com',    'Savings' },
    new List<String>{ 'Rohan', 'Mehta',   'rohan.mehta@example.com',   'Current' },
    new List<String>{ 'Sneha', 'Iyer',    'sneha.iyer@example.com',    'Savings' },
    new List<String>{ 'Vikram','Singh',   'vikram.singh@example.com',  'Savings' }
};
Set<String> emails = new Set<String>();
for (List<String> p : people) { emails.add(p[2]); }
Map<String, Contact> byEmail = new Map<String, Contact>();
for (Contact c : [SELECT Id, Email FROM Contact WHERE Email IN :emails]) { byEmail.put(c.Email, c); }
List<Contact> newContacts = new List<Contact>();
for (List<String> p : people) {
    if (!byEmail.containsKey(p[2])) {
        newContacts.add(new Contact(AccountId = holder.Id, FirstName = p[0], LastName = p[1], Email = p[2], Phone = '9000000000'));
    }
}
insert newContacts;
for (Contact c : newContacts) { byEmail.put(c.Email, c); }

// ---- KYC (masked references only) - Verified so approvals pass
List<KYC_Document__c> kycs = new List<KYC_Document__c>();
for (List<String> p : people) {
    Id cid = byEmail.get(p[2]).Id;
    if ([SELECT COUNT() FROM KYC_Document__c WHERE Customer__c = :cid AND Status__c = 'Verified'] == 0) {
        kycs.add(new KYC_Document__c(Customer__c = cid, Document_Type__c = 'Identity Proof', Document_Reference_Masked__c = 'XXXX4321',
            Status__c = 'Verified', Submitted_Date__c = Date.today(), Reviewed_Date__c = Date.today()));
    }
}
insert kycs;

// ---- applications -> Under Review -> Approved (trigger creates the active account)
List<Account_Application__c> apps = new List<Account_Application__c>();
for (Integer i = 0; i < people.size(); i++) {
    Id cid = byEmail.get(people[i][2]).Id;
    if ([SELECT COUNT() FROM Bank_Account__c WHERE Customer__c = :cid] == 0 && [SELECT COUNT() FROM Account_Application__c WHERE Customer__c = :cid] == 0) {
        apps.add(AccountApplicationService.submit(cid, people[i][3], Math.mod(i, 2) == 0 ? mumbai.Id : blr.Id, 'Nominee ' + people[i][1], 'Spouse', true));
    }
}
for (Account_Application__c a : apps) { a.Status__c = 'Under Review'; }
update apps;
for (Account_Application__c a : apps) { a.Status__c = 'Approved'; }
update apps;

for (Bank_Account__c b : [SELECT Account_Number__c, Account_Type__c, Customer__r.Email, Status__c FROM Bank_Account__c WHERE Customer__r.Email IN :emails ORDER BY Customer__r.Email]) {
    System.debug('ACCOUNT ' + b.Customer__r.Email + ' ' + b.Account_Type__c + ' ' + b.Account_Number__c + ' ' + b.Status__c);
}
System.debug('Holder Account Id (use when enabling portal users): ' + holder.Id);
