/** Builds CSV and PDF statements for an account the customer owns. PDF uses Blob.toPdf (basic HTML). */
public without sharing class StatementExportService {

    public class ExportFile {
        @AuraEnabled public String fileName;
        @AuraEnabled public String mimeType;
        @AuraEnabled public String base64;
        @AuraEnabled public Integer rowCount;
    }

    private static final String TZ = 'Asia/Kolkata';

    public static ExportFile build(Id customerId, Id accountId, Date fromDate, Date toDate, String format) {
        String fmt = String.isBlank(format) ? 'CSV' : format.toUpperCase();
        if (fmt != 'CSV' && fmt != 'PDF') {
            throw new BankingException('Choose CSV or PDF.');
        }
        if (fromDate != null && toDate != null && fromDate > toDate) {
            throw new BankingException('The start date must not be after the end date.');
        }
        List<StatementService.StatementRow> rows = StatementService.getRows(customerId, accountId, fromDate, toDate, null, null, 2000, 0);
        Bank_Account__c acc = [SELECT Account_Number__c, Account_Type__c, Ledger_Balance__c FROM Bank_Account__c WHERE Id = :accountId];
        String masked = MaskingUtil.maskAccount(acc.Account_Number__c);
        String period = (fromDate == null ? 'start' : String.valueOf(fromDate)) + ' to ' + (toDate == null ? 'today' : String.valueOf(toDate));

        ExportFile f = new ExportFile();
        f.rowCount = rows.size();
        String stamp = System.now().format('yyyyMMdd', TZ);
        String baseName = 'SmartBank_Statement_' + acc.Account_Number__c.right(4) + '_' + stamp;
        if (fmt == 'CSV') {
            f.fileName = baseName + '.csv';
            f.mimeType = 'text/csv';
            f.base64 = EncodingUtil.base64Encode(Blob.valueOf(toCsv(rows, masked, acc, period)));
        } else {
            f.fileName = baseName + '.pdf';
            f.mimeType = 'application/pdf';
            f.base64 = EncodingUtil.base64Encode(Blob.toPdf(toHtml(rows, masked, acc, period)));
        }
        AuditService.log('STATEMENT_EXPORTED', 'Bank_Account__c', accountId, fmt + ' ' + rows.size() + ' row(s), ' + period, 'Info');
        return f;
    }

    @TestVisible
    private static String toCsv(List<StatementService.StatementRow> rows, String masked, Bank_Account__c acc, String period) {
        List<String> lines = new List<String>();
        lines.add('SmartBank statement (SIMULATION - no real money)');
        lines.add('Account,' + csv(masked + ' ' + acc.Account_Type__c));
        lines.add('Period,' + csv(period));
        lines.add('Current ledger balance (INR),' + (acc.Ledger_Balance__c == null ? 0 : acc.Ledger_Balance__c));
        lines.add('');
        lines.add('Date,Reference,Type,Details,Debit,Credit,Balance');
        for (StatementService.StatementRow r : rows) {
            lines.add(String.join(new List<String>{
                csv(r.postedDate == null ? '' : r.postedDate.format('yyyy-MM-dd HH:mm', TZ)),
                csv(r.reference), csv(r.transactionType), csv(r.narrative),
                r.debit == null ? '' : String.valueOf(r.debit),
                r.credit == null ? '' : String.valueOf(r.credit),
                r.balanceAfter == null ? '' : String.valueOf(r.balanceAfter)
            }, ','));
        }
        return String.join(lines, '\r\n') + '\r\n';
    }

    @TestVisible
    private static String toHtml(List<StatementService.StatementRow> rows, String masked, Bank_Account__c acc, String period) {
        String h = '<html><body style="font-family:Helvetica,Arial,sans-serif;font-size:10px;">'
            + '<h2>SmartBank Account Statement</h2>'
            + '<p><b>SIMULATION - no real money. Not a bank document.</b></p>'
            + '<p>Account: ' + esc(masked) + ' (' + esc(acc.Account_Type__c) + ')<br/>Period: ' + esc(period)
            + '<br/>Current ledger balance: INR ' + (acc.Ledger_Balance__c == null ? 0 : acc.Ledger_Balance__c) + '</p>'
            + '<table border="1" cellpadding="3" cellspacing="0" width="100%"><tr>'
            + '<th>Date</th><th>Reference</th><th>Type</th><th>Details</th><th>Debit</th><th>Credit</th><th>Balance</th></tr>';
        for (StatementService.StatementRow r : rows) {
            h += '<tr><td>' + esc(r.postedDate == null ? '' : r.postedDate.format('dd-MMM-yyyy HH:mm', TZ)) + '</td>'
                + '<td>' + esc(r.reference) + '</td><td>' + esc(r.transactionType) + '</td><td>' + esc(r.narrative) + '</td>'
                + '<td align="right">' + (r.debit == null ? '' : String.valueOf(r.debit)) + '</td>'
                + '<td align="right">' + (r.credit == null ? '' : String.valueOf(r.credit)) + '</td>'
                + '<td align="right">' + (r.balanceAfter == null ? '' : String.valueOf(r.balanceAfter)) + '</td></tr>';
        }
        return h + '</table></body></html>';
    }

    private static String csv(String v) {
        if (v == null) {
            return '';
        }
        // neutralise spreadsheet formula injection, then quote
        String safe = v;
        if (safe.length() > 0 && (safe.startsWith('=') || safe.startsWith('+') || safe.startsWith('-') || safe.startsWith('@'))) {
            safe = '\'' + safe;
        }
        return '"' + safe.replace('"', '""') + '"';
    }

    private static String esc(String v) {
        return v == null ? '' : v.escapeHtml4();
    }
}
