/** Shared by Fixed_Deposit__c and Recurring_Deposit__c (identical lifecycle fields). */
public without sharing class DepositTriggerHandler {

    private static final Map<String, Set<String>> ALLOWED = new Map<String, Set<String>>{
        'Active' => new Set<String>{ 'Maturity Review', 'Matured', 'Closed Early', 'Cancelled' },
        'Maturity Review' => new Set<String>{ 'Matured', 'Closed Early' }
    };

    public static void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
        StatusTransitions.validate(newList, oldMap, 'Status__c', ALLOWED);
        for (SObject d : newList) {
            String newStatus = (String) d.get('Status__c');
            String oldStatus = (String) oldMap.get(d.Id).get('Status__c');
            if (newStatus == 'Matured' && oldStatus != 'Matured' && d.get('Maturity_Transaction__c') == null) {
                d.addError('Maturity can only be processed through the maturity service (no maturity transaction linked).');
            }
        }
    }
}
