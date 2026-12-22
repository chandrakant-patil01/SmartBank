/** Employee / manager entry points. Every method re-checks the required custom permission in the service layer. */
public with sharing class StaffOperationsController {

    @AuraEnabled
    public static TransactionController.TransferReceipt cashDeposit(String accountNumber, Decimal amount, String reference, String requestKey) {
        try {
            return TransactionController.toReceipt(CashOperationService.deposit(accountIdByNumber(accountNumber), amount, reference, requestKey));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static TransactionController.TransferReceipt cashWithdrawal(String accountNumber, Decimal amount, String reference, String requestKey) {
        try {
            return TransactionController.toReceipt(CashOperationService.withdraw(accountIdByNumber(accountNumber), amount, reference, requestKey));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static TransactionController.TransferReceipt reverseTransaction(String transactionReference, String reason) {
        try {
            List<Transaction__c> rows = [SELECT Id FROM Transaction__c WHERE Transaction_Reference__c = :transactionReference WITH USER_MODE LIMIT 1];
            if (rows.isEmpty()) {
                throw new BankingException('Transaction not found.');
            }
            return TransactionController.toReceipt(TransactionService.reverse(rows[0].Id, reason));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static TransactionController.TransferReceipt disburseLoan(Id loanId) {
        try {
            return TransactionController.toReceipt(LoanService.disburse(loanId));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static TransactionController.TransferReceipt clearCheque(Id chequeId) {
        try {
            return TransactionController.toReceipt(ChequeService.clear(chequeId));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static TransactionController.TransferReceipt processDepositMaturity(Id depositId) {
        try {
            return TransactionController.toReceipt(DepositProductService.processMaturity(depositId));
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static String submitCheque(String chequeRecordNumber, Decimal amount, Decimal confirmAmount, String payee, String depositAccountNumber) {
        try {
            ChequeService.submitForManager(chequeRecordNumber, amount, confirmAmount, payee, depositAccountNumber);
            return 'Cheque ' + chequeRecordNumber + ' sent to a manager for clearing.';
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Integer issueChequeBook(Id chequeBookId) {
        try {
            return ChequeService.issueChequeBook(chequeBookId);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    private static Id accountIdByNumber(String accountNumber) {
        if (String.isBlank(accountNumber)) {
            throw new BankingException('Enter the account number.');
        }
        List<Bank_Account__c> rows = [SELECT Id FROM Bank_Account__c WHERE Account_Number__c = :accountNumber.trim() WITH USER_MODE LIMIT 1];
        if (rows.isEmpty()) {
            throw new BankingException('Account not found.');
        }
        return rows[0].Id;
    }
}
