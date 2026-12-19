public with sharing class BillPaymentController {

    public class BillView {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String category;
        @AuraEnabled public String biller;
        @AuraEnabled public String consumerReference;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String status;
        @AuraEnabled public Datetime createdDate;
    }

    private static BillView toView(Bill_Payment__c b) {
        BillView v = new BillView();
        v.id = b.Id;
        v.name = b.Name;
        v.category = b.Biller_Category__c;
        v.biller = b.Biller_Name__c;
        v.consumerReference = b.Consumer_Reference__c;
        v.amount = b.Amount__c;
        v.status = b.Status__c;
        v.createdDate = b.CreatedDate;
        return v;
    }

    @AuraEnabled
    public static List<BillView> getMyBillPayments() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<BillView> out = new List<BillView>();
            for (Bill_Payment__c b : [
                SELECT Id, Name, Biller_Category__c, Biller_Name__c, Consumer_Reference__c, Amount__c, Status__c, CreatedDate
                FROM Bill_Payment__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 50
            ]) {
                out.add(toView(b));
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static BillView payBill(Id accountId, String category, String billerName, String consumerReference, Decimal amount, String requestKey) {
        try {
            Bill_Payment__c bp = BillPaymentService.pay(CustomerContext.requireContactId(), accountId, category, billerName, consumerReference, amount, requestKey);
            return toView([SELECT Id, Name, Biller_Category__c, Biller_Name__c, Consumer_Reference__c, Amount__c, Status__c, CreatedDate FROM Bill_Payment__c WHERE Id = :bp.Id]);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
