public with sharing class BeneficiaryController {

    public class BeneficiaryView {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String bankName;
        @AuraEnabled public String maskedAccount;
        @AuraEnabled public String ifsc;
        @AuraEnabled public String rail;
        @AuraEnabled public String status;
    }

    @AuraEnabled
    public static List<BeneficiaryView> getMyBeneficiaries() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<BeneficiaryView> out = new List<BeneficiaryView>();
            for (Beneficiary__c b : [
                SELECT Id, Name, Bank_Name__c, Account_Number__c, IFSC_Code__c, Preferred_Rail__c, Status__c
                FROM Beneficiary__c WHERE Customer__c = :contactId AND Status__c != 'Inactive' WITH USER_MODE ORDER BY Name
            ]) {
                BeneficiaryView v = new BeneficiaryView();
                v.id = b.Id;
                v.name = b.Name;
                v.bankName = b.Bank_Name__c;
                v.maskedAccount = MaskingUtil.maskAccount(b.Account_Number__c);
                v.ifsc = b.IFSC_Code__c;
                v.rail = b.Preferred_Rail__c;
                v.status = b.Status__c;
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id addBeneficiary(String name, String bankName, String accountNumber, String ifsc, String rail) {
        try {
            return BeneficiaryService.add(CustomerContext.requireContactId(), name, bankName, accountNumber, ifsc, rail).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static void deactivateBeneficiary(Id beneficiaryId) {
        try {
            BeneficiaryService.deactivate(CustomerContext.requireContactId(), beneficiaryId);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
