public with sharing class AccountApplicationController {

    public class BranchView {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String city;
        @AuraEnabled public String ifsc;
    }

    public class ApplicationView {
        @AuraEnabled public Id id;
        @AuraEnabled public String applicationNumber;
        @AuraEnabled public String accountType;
        @AuraEnabled public String status;
        @AuraEnabled public String branchName;
    }

    @AuraEnabled(cacheable=true)
    public static List<BranchView> getBranches() {
        try {
            List<BranchView> out = new List<BranchView>();
            for (Bank_Branch__c b : [SELECT Id, Name, City__c, IFSC_Code__c FROM Bank_Branch__c WHERE Active__c = true WITH USER_MODE ORDER BY Name]) {
                BranchView v = new BranchView();
                v.id = b.Id;
                v.name = b.Name;
                v.city = b.City__c;
                v.ifsc = b.IFSC_Code__c;
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id submitApplication(String accountType, Id branchId, String nomineeName, String nomineeRelationship, Boolean declarationAccepted) {
        try {
            Account_Application__c app = AccountApplicationService.submit(CustomerContext.requireContactId(), accountType, branchId, nomineeName, nomineeRelationship, declarationAccepted);
            return app.Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static List<ApplicationView> getMyApplications() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<ApplicationView> out = new List<ApplicationView>();
            for (Account_Application__c a : [
                SELECT Id, Name, Account_Type__c, Status__c, Branch__r.Name FROM Account_Application__c
                WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 50
            ]) {
                ApplicationView v = new ApplicationView();
                v.id = a.Id;
                v.applicationNumber = a.Name;
                v.accountType = a.Account_Type__c;
                v.status = a.Status__c;
                v.branchName = a.Branch__r == null ? null : a.Branch__r.Name;
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
    
}