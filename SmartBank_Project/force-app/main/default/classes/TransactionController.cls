public with sharing class TransactionController {

    public class TransferInput {
        @AuraEnabled public Id fromAccountId;
        @AuraEnabled public String mode;
        @AuraEnabled public String toAccountNumber;
        @AuraEnabled public Id beneficiaryId;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String remarks;
        @AuraEnabled public String idempotencyKey;
    }

    public class TransferReceipt {
        @AuraEnabled public String reference;
        @AuraEnabled public String status;
        @AuraEnabled public String transactionType;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public Decimal chargeAmount;
        @AuraEnabled public Datetime postedAt;
        @AuraEnabled public Boolean duplicate;
        @AuraEnabled public String message;
    }

    public static TransferReceipt toReceipt(TransactionService.Result r) {
        TransferReceipt t = new TransferReceipt();
        t.reference = r.reference;
        t.status = r.status;
        t.transactionType = r.transactionType;
        t.amount = r.amount;
        t.chargeAmount = r.chargeAmount;
        t.postedAt = r.postedAt;
        t.duplicate = r.duplicate;
        t.message = r.message;
        return t;
    }

    @AuraEnabled
    public static TransferReceipt submitTransfer(TransferInput input) {
        try {
            if (input == null) {
                throw new BankingException('Transfer details are missing.');
            }
            TransferService.TransferRequest req = new TransferService.TransferRequest();
            req.fromAccountId = input.fromAccountId;
            req.mode = input.mode;
            req.toAccountNumber = input.toAccountNumber;
            req.beneficiaryId = input.beneficiaryId;
            req.amount = input.amount;
            req.remarks = input.remarks;
            req.idempotencyKey = input.idempotencyKey;
            return toReceipt(TransferService.submit(CustomerContext.requireContactId(), req, BankingConstants.CHANNEL_PORTAL));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static List<StatementService.StatementRow> getTransactions(Id accountId, Date fromDate, Date toDate,
                                                                       String typeFilter, String statusFilter,
                                                                       Integer pageSize, Integer offset) {
        try {
            return StatementService.getRows(CustomerContext.requireContactId(), accountId, fromDate, toDate, typeFilter, statusFilter, pageSize, offset);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
