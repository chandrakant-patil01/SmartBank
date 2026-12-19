public without sharing class BeneficiaryTriggerHandler {

    private static final Map<String, Set<String>> ALLOWED = new Map<String, Set<String>>{
        'Pending Verification' => new Set<String>{ 'Active', 'Inactive' },
        'Active' => new Set<String>{ 'Inactive' },
        'Inactive' => new Set<String>{ 'Active', 'Pending Verification' }
    };

    public static void beforeInsert(List<Beneficiary__c> newList) {
        Integer coolingHours = BankingPolicyService.getInteger('BENEFICIARY_COOLING_HOURS');
        for (Beneficiary__c b : newList) {
            if (b.Activation_Date__c == null) {
                b.Activation_Date__c = System.now().addHours(coolingHours);
            }
            if (coolingHours <= 0 && (b.Status__c == null || b.Status__c == 'Pending Verification')) {
                b.Status__c = 'Active';
            }
        }
    }

    public static void beforeUpdate(List<Beneficiary__c> newList, Map<Id, Beneficiary__c> oldMap) {
        StatusTransitions.validate(newList, oldMap, 'Status__c', ALLOWED);
    }
}
