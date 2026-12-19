/** Simulated bill / recharge payment: debits the customer and credits the biller simulation GL. */
public without sharing class BillPaymentService {

    private static final Set<String> CATEGORIES = new Set<String>{ 'Electricity', 'Water', 'Gas', 'Mobile', 'Internet', 'DTH' };

    public static Bill_Payment__c pay(Id customerId, Id accountId, String category, String billerName, String consumerRef, Decimal amount, String requestKey) {
        if (!CATEGORIES.contains(category)) {
            throw new BankingException('Choose a valid biller category.');
        }
        if (String.isBlank(billerName) || String.isBlank(consumerRef)) {
            throw new BankingException('Biller name and consumer reference are required.');
        }
        if (String.isBlank(requestKey) || requestKey.length() > 50) {
            throw new BankingException('A valid request reference is required.');
        }
        TransactionService.Header h = new TransactionService.Header();
        h.transactionType = BankingConstants.TXN_BILL;
        h.idempotencyKey = 'BILL-' + accountId + '-' + requestKey;
        h.initiatingCustomerId = customerId;
        h.fromAccountId = accountId;
        h.amount = amount;
        h.counterpartyDetails = billerName.left(100);
        h.description = ('Bill payment (simulated) ' + category + ' - ' + billerName).left(255);
        List<LedgerService.Leg> legs = new List<LedgerService.Leg>{
            LedgerService.debit(accountId, amount, h.description),
            LedgerService.creditGl(BankingConstants.GL_BILLER, amount, h.description)
        };
        TransactionService.Result r = TransactionService.post(h, legs);
        if (r.duplicate) {
            List<Bill_Payment__c> existing = [SELECT Id, Status__c, Amount__c FROM Bill_Payment__c WHERE Transaction__c = :r.transactionId LIMIT 1];
            if (!existing.isEmpty()) {
                return existing[0];
            }
        }
        Bill_Payment__c bp = new Bill_Payment__c(
            Customer__c = customerId,
            Bank_Account__c = accountId,
            Biller_Category__c = category,
            Biller_Name__c = billerName.left(100),
            Consumer_Reference__c = consumerRef.left(40),
            Amount__c = amount,
            Status__c = 'Completed',
            Transaction__c = r.transactionId
        );
        insert bp;
        return bp;
    }
}
