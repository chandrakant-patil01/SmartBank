/** Converts exceptions into user-safe AuraHandledExceptions (no stack traces, no record details). */
public class ControllerSupport {
    public static AuraHandledException wrap(Exception e) {
        String msg;
        if (e instanceof BankingException) {
            msg = e.getMessage();
        } else if (e instanceof DmlException && ((DmlException) e).getNumDml() > 0) {
            msg = ((DmlException) e).getDmlMessage(0);   // validation-rule / trigger messages are written for users
        } else {
            String cid = AuditService.newCorrelationId();
            System.debug(LoggingLevel.ERROR, cid + ' ' + e.getTypeName() + ': ' + e.getMessage());
            msg = 'Something went wrong. Please try again or contact SmartBank support. Ref: ' + cid;
        }
        AuraHandledException ex = new AuraHandledException(msg);
        ex.setMessage(msg);
        return ex;
    }
}
