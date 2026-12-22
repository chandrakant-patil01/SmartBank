/** Approval queue for staff: customer requests waiting for a decision, with approve / reject. */
public with sharing class StaffApprovalController {

    public class QueueItem {
        @AuraEnabled public Id recordId;
        @AuraEnabled public String requestType;
        @AuraEnabled public String number_x;
        @AuraEnabled public String customerName;
        @AuraEnabled public String summary;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String status;
        @AuraEnabled public Datetime createdDate;
        @AuraEnabled public Boolean managerOnly;
        @AuraEnabled public Boolean canQuickDecide;
        @AuraEnabled public String approveLabel;
        @AuraEnabled public String rejectLabel;
    }

    @AuraEnabled
    public static List<QueueItem> getQueue() {
        try {
            BankingConstants.requirePermission(BankingConstants.PERM_REVIEW, 'You are not authorised to review customer requests.');
            Boolean isManager = BankingConstants.hasPermission(BankingConstants.PERM_MANAGER);
            Decimal limitAmt = BankingPolicyService.get('MANAGER_APPROVAL_LOAN_AMOUNT');
            List<QueueItem> out = new List<QueueItem>();

            for (Loan__c l : [
                SELECT Id, Name, Customer__r.Name, Loan_Type__c, Principal_Amount__c, Tenure_Months__c, Status__c, CreatedDate
                FROM Loan__c WHERE Status__c IN ('Submitted', 'Under Review')
                WITH USER_MODE ORDER BY CreatedDate LIMIT 100
            ]) {
                QueueItem i = base(l.Id, 'Loan', l.Name, l.Customer__r.Name, l.Status__c, l.CreatedDate);
                i.summary = l.Loan_Type__c + ' loan, ' + l.Tenure_Months__c + ' months';
                i.amount = l.Principal_Amount__c;
                i.managerOnly = limitAmt != null && l.Principal_Amount__c != null && l.Principal_Amount__c >= limitAmt;
                i.canQuickDecide = !i.managerOnly || isManager;
                out.add(i);
            }
            Boolean canIssue = BankingConstants.hasPermission(BankingConstants.PERM_CASH);
            for (Cheque_Book__c b : [
                SELECT Id, Name, Customer__r.Name, Leaves__c, Status__c, CreatedDate
                FROM Cheque_Book__c WHERE Status__c IN ('Requested', 'Approved')
                WITH USER_MODE ORDER BY CreatedDate LIMIT 100
            ]) {
                QueueItem i = base(b.Id, 'Cheque book', b.Name, b.Customer__r.Name, b.Status__c, b.CreatedDate);
                i.summary = b.Leaves__c + ' leaves';
                if (b.Status__c == 'Requested') {
                    i.managerOnly = true;
                    i.canQuickDecide = isManager;
                } else {
                    i.canQuickDecide = canIssue;
                    i.approveLabel = 'Issue book';
                    i.rejectLabel = 'Cancel';
                }
                out.add(i);
            }
            for (Cheque__c q : [
                SELECT Id, Name, Cheque_Number__c, Customer__r.Name, Amount__c, Payee_Name__c, Status__c, CreatedDate
                FROM Cheque__c WHERE Status__c = 'Deposited'
                WITH USER_MODE ORDER BY CreatedDate LIMIT 100
            ]) {
                QueueItem i = base(q.Id, 'Cheque clearing', q.Name, q.Customer__r.Name, q.Status__c, q.CreatedDate);
                i.summary = 'Cheque no. ' + q.Cheque_Number__c + (String.isBlank(q.Payee_Name__c) ? '' : ' payable to ' + q.Payee_Name__c);
                i.amount = q.Amount__c;
                i.managerOnly = true;
                i.canQuickDecide = isManager;
                i.approveLabel = 'Clear cheque';
                i.rejectLabel = 'Bounce';
                out.add(i);
            }
            for (Bank_Card__c c : [
                SELECT Id, Name, Customer__r.Name, Card_Type__c, Status__c, CreatedDate
                FROM Bank_Card__c WHERE Status__c = 'Requested'
                WITH USER_MODE ORDER BY CreatedDate LIMIT 100
            ]) {
                QueueItem i = base(c.Id, 'Card', c.Name, c.Customer__r.Name, c.Status__c, c.CreatedDate);
                i.summary = c.Card_Type__c + ' card';
                i.canQuickDecide = true;
                out.add(i);
            }
            for (Account_Application__c a : [
                SELECT Id, Name, Customer__r.Name, Account_Type__c, Status__c, Requires_Manager_Approval__c, CreatedDate
                FROM Account_Application__c WHERE Status__c IN ('Submitted', 'Under Review', 'On Hold')
                WITH USER_MODE ORDER BY CreatedDate LIMIT 100
            ]) {
                QueueItem i = base(a.Id, 'Account application', a.Name, a.Customer__r.Name, a.Status__c, a.CreatedDate);
                i.summary = a.Account_Type__c + ' account (verify KYC on the record)';
                i.managerOnly = a.Requires_Manager_Approval__c == true;
                i.canQuickDecide = false;   // KYC must be verified on the record itself
                out.add(i);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static String decide(Id recordId, String action, String note) {
        try {
            BankingConstants.requirePermission(BankingConstants.PERM_REVIEW, 'You are not authorised to review customer requests.');
            if (recordId == null || (action != 'approve' && action != 'reject')) {
                throw new BankingException('Choose approve or reject.');
            }
            Boolean approve = action == 'approve';
            String type = recordId.getSObjectType().getDescribe().getName();
            Id customerId;
            String label;
            String word = approve ? 'approved' : 'rejected';
            Boolean skipNotify = false;

            if (type == 'Loan__c') {
                Loan__c l = [SELECT Id, Customer__c, Status__c FROM Loan__c WHERE Id = :recordId WITH USER_MODE LIMIT 1];
                customerId = l.Customer__c;
                label = 'loan application';
                if (l.Status__c != 'Under Review' && l.Status__c != 'Submitted') {
                    throw new BankingException('This loan is no longer waiting for a decision.');
                }
                // Update a fresh record holding only Id + Status so read-only fields (Customer) are not checked.
                if (l.Status__c == 'Submitted') {
                    save(new Loan__c(Id = l.Id, Status__c = 'Under Review'));
                }
                save(new Loan__c(Id = l.Id, Status__c = approve ? 'Approved' : 'Rejected'));
            } else if (type == 'Cheque_Book__c') {
                Cheque_Book__c b = [SELECT Id, Customer__c, Status__c FROM Cheque_Book__c WHERE Id = :recordId WITH USER_MODE LIMIT 1];
                customerId = b.Customer__c;
                label = 'cheque book request';
                if (b.Status__c == 'Requested') {
                    BankingConstants.requirePermission(BankingConstants.PERM_MANAGER, 'Only a manager can approve or reject a cheque book request.');
                    if (approve) {
                        ChequeService.approveChequeBook(recordId);
                    } else {
                        save(new Cheque_Book__c(Id = b.Id, Status__c = 'Cancelled'));
                    }
                } else if (b.Status__c == 'Approved') {
                    if (approve) {
                        ChequeService.issueChequeBook(recordId);
                        word = 'issued';
                    } else {
                        BankingConstants.requirePermission(BankingConstants.PERM_MANAGER, 'Only a manager can cancel an approved cheque book.');
                        save(new Cheque_Book__c(Id = b.Id, Status__c = 'Cancelled'));
                    }
                } else {
                    throw new BankingException('This request has already been handled.');
                }
            } else if (type == 'Cheque__c') {
                Cheque__c q = [SELECT Id, Customer__c, Bank_Account__r.Customer__c, Status__c FROM Cheque__c WHERE Id = :recordId WITH USER_MODE LIMIT 1];
                customerId = q.Customer__c != null ? q.Customer__c : q.Bank_Account__r.Customer__c;
                label = 'cheque';
                if (q.Status__c != 'Deposited') {
                    throw new BankingException('This cheque is not waiting for clearing.');
                }
                if (approve) {
                    ChequeService.managerClear(recordId);
                    word = 'cleared';
                } else {
                    ChequeService.managerBounce(recordId, note);
                    word = 'returned unpaid';
                    skipNotify = true;   // ChequeService.bounce already sent the bounce alert
                }
            } else if (type == 'Bank_Card__c') {
                Bank_Card__c c = [SELECT Id, Customer__c, Status__c FROM Bank_Card__c WHERE Id = :recordId WITH USER_MODE LIMIT 1];
                customerId = c.Customer__c;
                label = 'card request';
                if (c.Status__c != 'Requested') {
                    throw new BankingException('This request has already been handled.');
                }
                if (approve) {
                    save(new Bank_Card__c(Id = c.Id, Status__c = 'Issued'));
                } else {
                    save(new Bank_Card__c(Id = c.Id, Status__c = 'Blocked', Block_Reason__c = 'Card request rejected by SmartBank'));
                }
            } else {
                throw new BankingException('Open this request on its record to review it.');
            }

            String decision = word;
            String body = 'Your ' + label + ' was ' + decision + '.' + (String.isBlank(note) ? '' : ' Note: ' + note.left(300));
            if (!skipNotify) NotificationService.queue(new List<Notification__c>{
                NotificationService.build(customerId, 'Your ' + label + ' was ' + decision, body, 'In-App', recordId, 'DECISION-' + recordId + '-' + decision)
            });
            AuditService.log('REQUEST_' + decision.toUpperCase().replace(' ', '_'), type, recordId, label + ' ' + decision, 'Info');
            return 'Request ' + decision + '.';
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    private static QueueItem base(Id id, String t, String num, String cust, String st, Datetime created) {
        QueueItem i = new QueueItem();
        i.recordId = id; i.requestType = t; i.number_x = num; i.customerName = cust; i.status = st; i.createdDate = created;
        i.managerOnly = false; i.canQuickDecide = false; i.approveLabel = 'Approve'; i.rejectLabel = 'Reject';
        return i;
    }

    /**
     * Status changes run in system mode AFTER the caller was checked for the review permission.
     * Staff have View All but not Modify All, so a with-sharing update on records owned by customers would be refused.
     */
    private without sharing class Writer {
        public void saveRecord(SObject rec) {
            update rec;
        }
    }

    private static void save(SObject rec) {
        new Writer().saveRecord(rec);
    }
}
