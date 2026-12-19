public with sharing class KYCController {

    public class KycView {
        @AuraEnabled public Id id;
        @AuraEnabled public String documentType;
        @AuraEnabled public String maskedReference;
        @AuraEnabled public String status;
        @AuraEnabled public Date submittedDate;
    }

    @AuraEnabled
    public static List<KycView> getMyKycDocuments() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<KycView> out = new List<KycView>();
            for (KYC_Document__c k : [
                SELECT Id, Document_Type__c, Document_Reference_Masked__c, Status__c, Submitted_Date__c
                FROM KYC_Document__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC
            ]) {
                KycView v = new KycView();
                v.id = k.Id;
                v.documentType = k.Document_Type__c;
                v.maskedReference = k.Document_Reference_Masked__c;
                v.status = k.Status__c;
                v.submittedDate = k.Submitted_Date__c;
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id submitKyc(String documentType, String maskedReference) {
        try {
            return KYCService.submit(CustomerContext.requireContactId(), documentType, maskedReference).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
