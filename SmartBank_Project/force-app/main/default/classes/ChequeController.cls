public with sharing class ChequeController {

    public class ChequeBookView {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String accountMasked;
        @AuraEnabled public String status;
        @AuraEnabled public Decimal leaves;
        @AuraEnabled public Decimal startNumber;
        @AuraEnabled public Decimal endNumber;
    }

    public class ChequeView {
        @AuraEnabled public Id id;
        @AuraEnabled public String chequeNumber;
        @AuraEnabled public String accountMasked;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String payee;
        @AuraEnabled public String status;
        @AuraEnabled public Boolean canStop;
    }

    @AuraEnabled
    public static List<ChequeBookView> getMyChequeBooks() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<ChequeBookView> out = new List<ChequeBookView>();
            for (Cheque_Book__c b : [
                SELECT Id, Name, Status__c, Leaves__c, Start_Number__c, End_Number__c, Bank_Account__r.Account_Number__c
                FROM Cheque_Book__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 50
            ]) {
                ChequeBookView v = new ChequeBookView();
                v.id = b.Id;
                v.name = b.Name;
                v.accountMasked = MaskingUtil.maskAccount(b.Bank_Account__r.Account_Number__c);
                v.status = b.Status__c;
                v.leaves = b.Leaves__c;
                v.startNumber = b.Start_Number__c;
                v.endNumber = b.End_Number__c;
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static List<ChequeView> getMyCheques() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<ChequeView> out = new List<ChequeView>();
            for (Cheque__c c : [
                SELECT Id, Cheque_Number__c, Amount__c, Payee_Name__c, Status__c, Bank_Account__r.Account_Number__c
                FROM Cheque__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY Cheque_Number__c DESC LIMIT 200
            ]) {
                ChequeView v = new ChequeView();
                v.id = c.Id;
                v.chequeNumber = c.Cheque_Number__c;
                v.accountMasked = MaskingUtil.maskAccount(c.Bank_Account__r.Account_Number__c);
                v.amount = c.Amount__c;
                v.payee = c.Payee_Name__c;
                v.status = c.Status__c;
                v.canStop = c.Status__c == 'Issued' || c.Status__c == 'Deposited';
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id requestChequeBook(Id accountId, Integer leaves) {
        try {
            return ChequeService.requestBook(CustomerContext.requireContactId(), accountId, leaves).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static void stopCheque(Id chequeId, String reason) {
        try {
            ChequeService.customerStop(CustomerContext.requireContactId(), chequeId, reason);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
