public without sharing class BankAccountService {

    /** Customer sets the default account; ownership is verified server-side. */
    public static void setDefault(Id customerId, Id accountId) {
        List<Bank_Account__c> mine = [
            SELECT Id, Is_Default__c, Status__c FROM Bank_Account__c WHERE Customer__c = :customerId
        ];
        Bank_Account__c target = null;
        for (Bank_Account__c a : mine) {
            if (a.Id == accountId) {
                target = a;
            }
        }
        if (target == null) {
            throw new BankingException('The selected account is not available.');
        }
        if (target.Status__c == 'Closed') {
            throw new BankingException('A closed account cannot be the default account.');
        }
        List<Bank_Account__c> updates = new List<Bank_Account__c>();
        for (Bank_Account__c a : mine) {
            Boolean shouldBeDefault = a.Id == accountId;
            if (a.Is_Default__c != shouldBeDefault) {
                updates.add(new Bank_Account__c(Id = a.Id, Is_Default__c = shouldBeDefault));
            }
        }
        if (!updates.isEmpty()) {
            update updates;
        }
    }

    /** Staff status change with mandatory reason and audit trail (e.g. freeze / unfreeze / close). */
    public static void changeStatus(Id accountId, String newStatus, String reason) {
        BankingConstants.requirePermission(BankingConstants.PERM_REVIEW, 'You do not have permission to change account status.');
        if (String.isBlank(reason)) {
            throw new BankingException('A reason is required.');
        }
        Bank_Account__c acc = [SELECT Id, Status__c FROM Bank_Account__c WHERE Id = :accountId FOR UPDATE];
        String oldStatus = acc.Status__c;
        acc.Status__c = newStatus;
        update acc;
        AuditService.log('ACCOUNT_STATUS_CHANGED', 'Bank_Account__c', accountId,
            oldStatus + ' -> ' + newStatus + ': ' + reason, newStatus == 'Frozen' ? 'Warning' : 'Info');
    }
}
