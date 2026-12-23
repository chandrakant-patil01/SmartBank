public with sharing class KYCController {

    public class KycView {
        @AuraEnabled public Id id;
        @AuraEnabled public String documentType;
        @AuraEnabled public String maskedReference;
        @AuraEnabled public String status;
        @AuraEnabled public Date submittedDate;
        @AuraEnabled public String reviewNotes;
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
            Set<Id> ids = new Set<Id>();
            for (KycView v : out) {
                ids.add(v.id);
            }
            Map<Id, String> notes = notesFor(ids);
            for (KycView v : out) {
                v.reviewNotes = notes.get(v.id);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    /** Review notes written for the customer (for example the reason a document was rejected). */
    private without sharing class NotesReader {
        public Map<Id, String> read(Set<Id> ids) {
            Map<Id, String> m = new Map<Id, String>();
            for (KYC_Document__c k : [SELECT Id, Review_Notes__c FROM KYC_Document__c WHERE Id IN :ids AND Status__c IN ('Rejected', 'Resubmission Required')]) {
                m.put(k.Id, k.Review_Notes__c);
            }
            return m;
        }
    }

    private static Map<Id, String> notesFor(Set<Id> ids) {
        return new NotesReader().read(ids);
    }

    @AuraEnabled
    public static Id submitKycWithFile(String documentType, String maskedReference, String fileName, String base64Data) {
        try {
            return KYCService.submitWithFile(CustomerContext.requireContactId(), documentType, maskedReference, fileName, base64Data).Id;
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
