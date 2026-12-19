public without sharing class KYCService {

    private static final Set<String> REVIEW_OUTCOMES = new Set<String>{ 'Verified', 'Rejected', 'Resubmission Required', 'Pending' };

    /** Customer submits KYC metadata. Only a masked reference is accepted - never a full identity number. */
    public static KYC_Document__c submit(Id customerId, String documentType, String maskedReference) {
        if (String.isBlank(documentType)) {
            throw new BankingException('Choose a document type.');
        }
        if (String.isNotBlank(maskedReference)) {
            // Only masked values are accepted: any number of X / * / - / space, then at most 4 visible characters.
            if (maskedReference.length() > 20 || !Pattern.matches('^[Xx*\\- ]*[A-Za-z0-9]{0,4}$', maskedReference)) {
                throw new BankingException('For your security, enter only a masked reference (for example XXXX1234).');
            }
        }
        KYC_Document__c doc = new KYC_Document__c(
            Customer__c = customerId,
            Document_Type__c = documentType,
            Document_Reference_Masked__c = maskedReference,
            Status__c = 'Pending',
            Submitted_Date__c = Date.today()
        );
        insert doc;
        return doc;
    }

    /** Employee review decision; records reviewer, date, notes and an audit entry. */
    public static void review(Id kycId, String outcome, String notes) {
        BankingConstants.requirePermission(BankingConstants.PERM_REVIEW, 'You do not have permission to review KYC.');
        if (!REVIEW_OUTCOMES.contains(outcome)) {
            throw new BankingException('Invalid KYC outcome.');
        }
        KYC_Document__c doc = [SELECT Id, Status__c FROM KYC_Document__c WHERE Id = :kycId FOR UPDATE];
        String before = doc.Status__c;
        doc.Status__c = outcome;
        doc.Reviewer__c = UserInfo.getUserId();
        doc.Reviewed_Date__c = Date.today();
        doc.Review_Notes__c = notes;
        update doc;
        AuditService.log('KYC_REVIEWED', 'KYC_Document__c', kycId, before + ' -> ' + outcome, 'Info');
    }
}
