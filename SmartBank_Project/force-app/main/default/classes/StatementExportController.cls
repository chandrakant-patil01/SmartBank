public with sharing class StatementExportController {
    @AuraEnabled
    public static StatementExportService.ExportFile exportStatement(Id accountId, Date fromDate, Date toDate, String format) {
        try {
            return StatementExportService.build(CustomerContext.requireContactId(), accountId, fromDate, toDate, format);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
