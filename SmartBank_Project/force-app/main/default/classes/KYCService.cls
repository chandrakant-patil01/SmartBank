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
        StaffAlertService.notifyStaff('KYC document submitted', documentType + ' is waiting for verification.', doc.Id, false);
        return doc;
    }

    private static final Set<String> ALLOWED_EXT = new Set<String>{ 'pdf', 'jpg', 'jpeg', 'png' };
    private static final Integer MAX_BYTES = 3 * 1024 * 1024;

    /** Customer submits a KYC record together with an uploaded document file (stored as a File on the record). */
    public static KYC_Document__c submitWithFile(Id customerId, String documentType, String maskedReference, String fileName, String base64Data) {
        if (String.isBlank(fileName) || String.isBlank(base64Data)) {
            throw new BankingException('Choose a document file to upload.');
        }
        String ext = fileName.substringAfterLast('.').toLowerCase();
        if (!ALLOWED_EXT.contains(ext)) {
            throw new BankingException('Upload a PDF, JPG or PNG file.');
        }
        Blob body = EncodingUtil.base64Decode(base64Data);
        if (body.size() == 0 || body.size() > MAX_BYTES) {
            throw new BankingException('The file must be between 1 byte and 3 MB.');
        }
        KYC_Document__c doc = submit(customerId, documentType, maskedReference);
        insert new ContentVersion(
            Title = fileName.left(240),
            PathOnClient = fileName.left(240),
            VersionData = body,
            FirstPublishLocationId = doc.Id
        );
        AuditService.log('KYC_SUBMITTED', 'KYC_Document__c', doc.Id, documentType + ' uploaded', 'Info');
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
        if (outcome == 'Verified') {
            alertManagersIfApplicationWaiting(kycId);
        }
    }

    /** KYC verified: tell managers the customer's account application can now be approved. */
    private static void alertManagersIfApplicationWaiting(Id kycId) {
        List<KYC_Document__c> k = [SELECT Customer__c FROM KYC_Document__c WHERE Id = :kycId];
        if (k.isEmpty()) {
            return;
        }
        List<Account_Application__c> apps = [
            SELECT Id FROM Account_Application__c
            WHERE Customer__c = :k[0].Customer__c AND Status__c IN ('Submitted', 'Under Review', 'On Hold') LIMIT 1
        ];
        if (!apps.isEmpty()) {
            StaffAlertService.notifyStaff('Account application ready for approval',
                'KYC is verified. The account application can now be approved or rejected.', apps[0].Id, true);
        }
    }
}
