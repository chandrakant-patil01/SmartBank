/**
 * Statement / history queries. Runs in system mode but ONLY ever returns ledger rows of an account that is
 * verified to belong to the supplied customer, so no other customer's data can be returned.
 */
public without sharing class StatementService {

    public class StatementRow {
        @AuraEnabled public Id entryId;
        @AuraEnabled public String reference;
        @AuraEnabled public String transactionType;
        @AuraEnabled public String status;
        @AuraEnabled public Datetime postedDate;
        @AuraEnabled public String narrative;
        @AuraEnabled public Decimal debit;
        @AuraEnabled public Decimal credit;
        @AuraEnabled public Decimal balanceAfter;
    }

    public static List<StatementRow> getRows(Id customerId, Id accountId, Date fromDate, Date toDate,
                                             String typeFilter, String statusFilter, Integer pageSize, Integer offset) {
        Integer owned = [SELECT COUNT() FROM Bank_Account__c WHERE Id = :accountId AND Customer__c = :customerId];
        if (owned == 0) {
            throw new BankingException('The selected account is not available.');
        }
        Integer size = pageSize == null || pageSize <= 0 ? 20 : Math.min(pageSize, 2000);
        Integer skip = offset == null || offset < 0 ? 0 : offset;

        String soql = 'SELECT Id, Entry_Type__c, Amount__c, Balance_After__c, Posted_Date__c, Narrative__c, '
            + 'Transaction__r.Transaction_Reference__c, Transaction__r.Transaction_Type__c, Transaction__r.Status__c '
            + 'FROM Ledger_Entry__c WHERE Bank_Account__c = :accountId';
        Map<String, Object> binds = new Map<String, Object>{ 'accountId' => accountId };
        if (fromDate != null) {
            soql += ' AND Posted_Date__c >= :fromDt';
            binds.put('fromDt', Datetime.newInstance(fromDate, Time.newInstance(0, 0, 0, 0)));
        }
        if (toDate != null) {
            soql += ' AND Posted_Date__c < :toDt';
            binds.put('toDt', Datetime.newInstance(toDate.addDays(1), Time.newInstance(0, 0, 0, 0)));
        }
        if (String.isNotBlank(typeFilter)) {
            soql += ' AND Transaction__r.Transaction_Type__c = :typeFilter';
            binds.put('typeFilter', typeFilter);
        }
        if (String.isNotBlank(statusFilter)) {
            soql += ' AND Transaction__r.Status__c = :statusFilter';
            binds.put('statusFilter', statusFilter);
        }
        soql += ' ORDER BY Posted_Date__c DESC, Id DESC LIMIT :size OFFSET :skip';
        binds.put('size', size);
        binds.put('skip', skip);

        List<StatementRow> rows = new List<StatementRow>();
        for (Ledger_Entry__c e : (List<Ledger_Entry__c>) Database.queryWithBinds(soql, binds, AccessLevel.SYSTEM_MODE)) {
            StatementRow r = new StatementRow();
            r.entryId = e.Id;
            r.reference = e.Transaction__r.Transaction_Reference__c;
            r.transactionType = e.Transaction__r.Transaction_Type__c;
            r.status = e.Transaction__r.Status__c;
            r.postedDate = e.Posted_Date__c;
            r.narrative = e.Narrative__c;
            r.debit = e.Entry_Type__c == BankingConstants.DEBIT ? e.Amount__c : null;
            r.credit = e.Entry_Type__c == BankingConstants.CREDIT ? e.Amount__c : null;
            r.balanceAfter = e.Balance_After__c;
            rows.add(r);
        }
        return rows;
    }
}
